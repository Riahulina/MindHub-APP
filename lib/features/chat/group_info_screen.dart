import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/api_exception.dart';
import '../../core/theme.dart';
import '../auth/auth_controller.dart';
import 'chat_models.dart';
import 'chat_repository.dart';
import 'chat_widgets.dart';
import 'group_widgets.dart';

/// Info grup: anggota dan peran, tambah/keluarkan anggota, bisukan, ganti nama, keluar.
class GroupInfoScreen extends StatefulWidget {
  const GroupInfoScreen({super.key, required this.conversationId});

  final int conversationId;

  @override
  State<GroupInfoScreen> createState() => _GroupInfoScreenState();
}

class _GroupInfoScreenState extends State<GroupInfoScreen> {
  late final ChatRepository _repo;
  late final int _myId;
  late final bool _platformAdmin;
  ConversationItem? _c;
  bool _loading = true;
  bool _busy = false;
  bool _confirmLeave = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthController>().user!;
    _myId = user.id;
    _platformAdmin = user.isAdmin;
    _repo = ChatRepository(context.read<ApiClient>(), _myId);
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      _c = await _repo.conversation(widget.conversationId);
    } on ApiException catch (e) {
      _error = e.message;
    }
    if (mounted) setState(() => _loading = false);
  }

  void _snack(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(m)));
  }

  Future<void> _run(Future<ConversationItem> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final r = await action();
      if (mounted) setState(() => _c = r);
    } on ApiException catch (e) {
      _snack(e.message);
    }
    if (mounted) setState(() => _busy = false);
  }

  bool get _canManage => (_c?.canManage ?? false) || _platformAdmin;

  /// Grup bawaan komunitas: anggota mengikuti komunitas, jadi tambah/keluarkan/peran dikunci (kecuali moderasi admin).
  bool get _isCommunity => _c?.isCommunityGroup ?? false;
  bool get _canAdd => _canManage && !_isCommunity;
  bool get _canRename => _canManage && (!_isCommunity || _platformAdmin);

  Future<void> _rename() async {
    final c = _c!;
    final title = TextEditingController(text: c.title ?? '');
    final desc = TextEditingController(text: c.description ?? '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ubah info grup'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: title, maxLength: 60, decoration: const InputDecoration(labelText: 'Nama grup')),
            TextField(controller: desc, maxLength: 300, maxLines: 2, decoration: const InputDecoration(labelText: 'Deskripsi')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Simpan')),
        ],
      ),
    );
    final t = title.text.trim();
    final d = desc.text.trim();
    if (ok != true || t.isEmpty) return;
    await _run(() => _repo.updateGroup(c.id, title: t, description: d));
  }

  Future<void> _addMembers() async {
    final c = _c!;
    final picked = <int, ChatUser>{};
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
          child: SizedBox(
            height: MediaQuery.of(ctx).size.height * 0.75,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Tambah anggota', style: AppTheme.heading(18)),
                  const SizedBox(height: 10),
                  Expanded(
                    child: SingleChildScrollView(
                      child: UserSearchPicker(
                        repo: _repo,
                        selected: picked,
                        excludeIds: c.members.map((m) => m.id).toSet(),
                        onToggle: (u) => setS(() {
                          if (picked.containsKey(u.id)) {
                            picked.remove(u.id);
                          } else {
                            picked[u.id] = u;
                          }
                        }),
                      ),
                    ),
                  ),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                    onPressed: picked.isEmpty ? null : () => Navigator.pop(ctx, true),
                    child: Text('Tambahkan (${picked.length})'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (ok == true && picked.isNotEmpty) {
      await _run(() => _repo.addMembers(c.id, picked.keys.toList()));
    }
  }

  Future<void> _memberAction(ChatUser u, String action) async {
    final c = _c!;
    switch (action) {
      case 'admin':
        await _run(() => _repo.setRole(c.id, u.id, 'admin'));
      case 'member':
        await _run(() => _repo.setRole(c.id, u.id, 'member'));
      case 'remove':
        final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text('Keluarkan ${u.name}?'),
            content: const Text('Anggota ini tidak akan bisa membaca atau mengirim pesan di grup lagi.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
              TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Keluarkan', style: TextStyle(color: AppColors.red))),
            ],
          ),
        );
        if (ok == true) await _run(() => _repo.removeMember(c.id, u.id));
    }
  }

  Future<void> _toggleMute(bool v) async {
    final c = _c!;
    try {
      await _repo.setMuted(c.id, v);
      await _load();
    } on ApiException catch (e) {
      _snack(e.message);
    }
  }

  Future<void> _leave() async {
    if (!_confirmLeave) {
      setState(() => _confirmLeave = true);
      return;
    }
    setState(() => _busy = true);
    try {
      await _repo.leaveGroup(_c!.id);
      if (mounted) context.pop('left');
    } on ApiException catch (e) {
      if (mounted) setState(() => _busy = false);
      _snack(e.message);
    }
  }

  String _roleLabel(String? r) => r == 'owner' ? 'Pembuat' : (r == 'admin' ? 'Admin' : '');

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Info grup', style: AppTheme.heading(20)),
        backgroundColor: AppColors.bg,
        surfaceTintColor: Colors.transparent,
      ),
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
              : _body(_c!),
    );
  }

  Widget _body(ConversationItem c) {
    final me = c.me;
    final myRole = c.myRole;
    final members = [...c.members]..sort((a, b) {
        int rank(String? r) => r == 'owner' ? 0 : (r == 'admin' ? 1 : 2);
        final d = rank(a.role).compareTo(rank(b.role));
        return d != 0 ? d : a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });

    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
      children: [
        Center(
          child: CircleAvatar(
            radius: 44,
            backgroundColor: AppColors.pale,
            child: const Icon(Icons.groups_rounded, color: AppColors.blue, size: 46),
          ),
        ),
        const SizedBox(height: 12),
        Center(child: Text(c.title ?? 'Grup', textAlign: TextAlign.center, style: AppTheme.heading(21))),
        const SizedBox(height: 4),
        Center(child: Text('${c.memberCount} anggota', style: const TextStyle(color: AppColors.gray))),
        if ((c.description ?? '').isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(c.description!, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.gray, height: 1.4)),
        ],
        if (_canRename) ...[
          const SizedBox(height: 10),
          Center(
            child: TextButton.icon(onPressed: _busy ? null : _rename, icon: const Icon(Icons.edit_outlined, size: 18), label: const Text('Ubah nama & deskripsi')),
          ),
        ],
        if (_platformAdmin && me == null)
          Container(
            margin: const EdgeInsets.only(top: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: const Color(0xFFFEF3C7), borderRadius: BorderRadius.circular(14)),
            child: const Text('Kamu melihat grup ini sebagai admin MIND-HUB (moderasi).', style: TextStyle(fontSize: 13.5, height: 1.4)),
          ),
        if (_isCommunity)
          Container(
            margin: const EdgeInsets.only(top: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: const Color(0xFFE8F0FE), borderRadius: BorderRadius.circular(14)),
            child: const Text('Grup bawaan komunitas: anggotanya otomatis mengikuti anggota komunitas.', style: TextStyle(fontSize: 13.5, height: 1.4)),
          ),
        const SizedBox(height: 10),
        if (me != null)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Bisukan notifikasi'),
            subtitle: const Text('Pesan tetap masuk, tapi tanpa notifikasi push.'),
            value: c.muted,
            onChanged: _busy ? null : _toggleMute,
          ),
        const Divider(),
        Row(
          children: [
            Expanded(child: Text('Anggota', style: AppTheme.heading(17))),
            if (_canAdd)
              TextButton.icon(onPressed: _busy ? null : _addMembers, icon: const Icon(Icons.person_add_alt_1_rounded, size: 19), label: const Text('Tambah')),
          ],
        ),
        for (final u in members)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: ChatAvatar(name: u.name, url: u.avatarUrl, radius: 22),
            title: Text(u.id == _myId ? '${u.name} (Kamu)' : u.name, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: u.username == null ? null : Text('@${u.username}'),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              if (_roleLabel(u.role).isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(color: const Color(0xFFE8F0FE), borderRadius: BorderRadius.circular(12)),
                  child: Text(_roleLabel(u.role), style: const TextStyle(color: AppColors.blue, fontSize: 12, fontWeight: FontWeight.w600)),
                ),
              if (_canManage && u.id != _myId && u.role != 'owner' && (!_isCommunity || _platformAdmin) && (myRole == 'owner' || _platformAdmin || u.role == 'member'))
                PopupMenuButton<String>(
                  icon: const Icon(Icons.more_vert_rounded, color: AppColors.gray),
                  onSelected: (a) => _memberAction(u, a),
                  itemBuilder: (_) => [
                    if (myRole == 'owner' && !_isCommunity) PopupMenuItem(value: u.role == 'admin' ? 'member' : 'admin', child: Text(u.role == 'admin' ? 'Jadikan anggota biasa' : 'Jadikan admin grup')),
                    const PopupMenuItem(value: 'remove', child: Text('Keluarkan')),
                  ],
                ),
            ]),
          ),
        if (me != null && !(_isCommunity && myRole == 'owner')) ...[
          const SizedBox(height: 18),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48), foregroundColor: AppColors.red, side: const BorderSide(color: AppColors.red)),
            onPressed: _busy ? null : _leave,
            icon: const Icon(Icons.logout_rounded),
            label: Text(_confirmLeave ? 'Ketuk lagi untuk keluar' : 'Keluar dari grup'),
          ),
        ],
      ],
    );
  }
}

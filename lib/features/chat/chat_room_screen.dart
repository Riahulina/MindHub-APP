import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/file_cache.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../auth/auth_controller.dart';
import 'chat_models.dart';
import 'chat_repository.dart';
import 'chat_room_controller.dart';
import 'chat_widgets.dart';

class ChatRoomScreen extends StatelessWidget {
  const ChatRoomScreen({super.key, required this.conversationId});

  final int conversationId;

  @override
  Widget build(BuildContext context) {
    final myId = context.read<AuthController>().user!.id;
    return ChangeNotifierProvider(
      create: (c) => ChatRoomController(ChatRepository(c.read<ApiClient>(), myId), conversationId, myId)..init(),
      child: const _RoomView(),
    );
  }
}

class _RoomView extends StatefulWidget {
  const _RoomView();

  @override
  State<_RoomView> createState() => _RoomViewState();
}

class _RoomViewState extends State<_RoomView> with WidgetsBindingObserver {
  final _scroll = ScrollController();
  final _input = TextEditingController();
  final _focus = FocusNode();
  bool _hasText = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scroll.addListener(() {
      // Daftar dibalik: ujung "maxScrollExtent" = pesan paling lama.
      if (_scroll.hasClients && _scroll.position.pixels >= _scroll.position.maxScrollExtent - 240) {
        context.read<ChatRoomController>().loadOlder();
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    context.read<ChatRoomController>().setForeground(state == AppLifecycleState.resumed);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scroll.dispose();
    _input.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _input.text;
    if (text.trim().isEmpty) return;
    final c = context.read<ChatRoomController>();
    _input.clear();
    setState(() => _hasText = false);
    final f = c.send(text);
    if (_scroll.hasClients) {
      _scroll.animateTo(0, duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
    }
    await f;
  }

  Future<void> _attach() async {
    final kind = await showModalBottomSheet<String>(
      context: context,
      builder: (s) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(leading: const Icon(Icons.image_outlined), title: const Text('Foto'), onTap: () => Navigator.pop(s, 'image')),
          ListTile(leading: const Icon(Icons.insert_drive_file_outlined), title: const Text('Dokumen'), onTap: () => Navigator.pop(s, 'doc')),
        ]),
      ),
    );
    if (kind == null || !mounted) return;
    final c = context.read<ChatRoomController>();
    try {
      final picked = kind == 'image'
          ? await FilePicker.pickFiles(type: FileType.image)
          : await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: chatFileExtensions);
      if (picked.isEmpty || !mounted) return;
      final file = picked.first;
      final size = await file.length() ?? 0;
      if (size > maxChatUploadBytes) {
        _toast('Ukuran berkas maksimal 20 MB.');
        return;
      }
      final caption = _input.text;
      _input.clear();
      setState(() => _hasText = false);
      final f = c.sendFile(file, size, caption: caption);
      if (_scroll.hasClients) {
        _scroll.animateTo(0, duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
      }
      await f;
    } catch (_) {
      if (mounted) _toast('Tidak bisa memilih berkas.');
    }
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _showActions(ChatMessage m) async {
    final c = context.read<ChatRoomController>();
    if (m.isPending) {
      if (m.state == SendState.failed) {
        final act = await showModalBottomSheet<String>(
          context: context,
          builder: (s) => SafeArea(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              ListTile(leading: const Icon(Icons.refresh_rounded), title: const Text('Kirim ulang'), onTap: () => Navigator.pop(s, 'retry')),
              ListTile(
                  leading: const Icon(Icons.delete_outline_rounded, color: AppColors.red),
                  title: const Text('Buang pesan', style: TextStyle(color: AppColors.red)),
                  onTap: () => Navigator.pop(s, 'discard')),
            ]),
          ),
        );
        if (act == 'retry') c.retry(m);
        if (act == 'discard') c.discard(m);
      }
      return;
    }

    final mine = m.senderId == c.myId;
    final isGroup = c.info?.isGroup ?? false;
    // Admin MIND-HUB boleh menghapus pesan siapa pun di grup (moderasi).
    final canDelete = mine || (isGroup && (context.read<AuthController>().user?.isAdmin ?? false));
    final act = await showModalBottomSheet<String>(
      context: context,
      builder: (s) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(leading: const Icon(Icons.reply_rounded), title: const Text('Balas'), onTap: () => Navigator.pop(s, 'reply')),
          if ((m.body ?? '').isNotEmpty)
            ListTile(leading: const Icon(Icons.copy_rounded), title: const Text('Salin'), onTap: () => Navigator.pop(s, 'copy')),
          if (canDelete)
            ListTile(
              leading: const Icon(Icons.delete_outline_rounded, color: AppColors.red),
              title: const Text('Hapus', style: TextStyle(color: AppColors.red)),
              onTap: () => Navigator.pop(s, 'delete'),
            ),
        ]),
      ),
    );
    if (!mounted) return;
    switch (act) {
      case 'reply':
        c.setReplyTo(m);
        _focus.requestFocus();
      case 'copy':
        await Clipboard.setData(ClipboardData(text: m.body ?? ''));
        _toast('Pesan disalin.');
      case 'delete':
        final ok = await showDialog<bool>(
          context: context,
          builder: (d) => AlertDialog(
            title: const Text('Hapus pesan ini?'),
            content: Text(isGroup ? 'Pesan akan hilang dari grup untuk semua anggota.' : 'Pesan akan hilang dari percakapan untuk kalian berdua.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Batal')),
              TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('Hapus', style: TextStyle(color: AppColors.red))),
            ],
          ),
        );
        if (ok == true) {
          final done = await c.delete(m);
          if (!done && mounted) _toast('Gagal menghapus pesan. Coba lagi.');
        }
    }
  }

  Future<void> _openGroupInfo(ChatRoomController c) async {
    final r = await context.push<String>('/chat/${c.conversationId}/info');
    if (!mounted) return;
    if (r == 'left') {
      context.pop();
    } else {
      c.refreshInfo();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ChatRoomController>();
    final other = c.info?.other;
    final name = c.info?.displayName ?? 'Chat';
    final isGroup = c.info?.isGroup ?? false;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.bg,
        surfaceTintColor: Colors.transparent,
        titleSpacing: 0,
        title: InkWell(
          onTap: isGroup ? () => _openGroupInfo(c) : null,
          child: Row(
            children: [
              if (isGroup)
                const CircleAvatar(radius: 19, backgroundColor: AppColors.pale, child: Icon(Icons.groups_rounded, color: AppColors.blue, size: 22))
              else
                ChatAvatar(name: name, url: other?.avatarUrl, radius: 19),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.heading(16.5).copyWith(fontWeight: FontWeight.w600)),
                    if (isGroup)
                      Text('${c.info!.memberCount} anggota', maxLines: 1, style: const TextStyle(color: AppColors.gray, fontSize: 12.5, fontWeight: FontWeight.w400))
                    else if (other?.username != null)
                      Text('@${other!.username}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.gray, fontSize: 12.5, fontWeight: FontWeight.w400)),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          if (isGroup) IconButton(tooltip: 'Info grup', icon: const Icon(Icons.info_outline_rounded), onPressed: () => _openGroupInfo(c)),
        ],
      ),
      body: Column(
        children: [
          Expanded(child: _body(c, name)),
          if (c.replyTo != null) _ReplyBar(message: c.replyTo!, c: c),
          _InputBar(
            controller: _input,
            focus: _focus,
            hasText: _hasText,
            onChanged: (v) {
              final has = v.trim().isNotEmpty;
              if (has != _hasText) setState(() => _hasText = has);
            },
            onSend: _send,
            onAttach: _attach,
          ),
        ],
      ),
    );
  }

  Widget _body(ChatRoomController c, String name) {
    if (c.loading) return const Center(child: CircularProgressIndicator());
    if (c.error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(c.error!, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.gray)),
            const SizedBox(height: 14),
            OutlinedButton(onPressed: c.init, child: const Text('Coba lagi')),
          ]),
        ),
      );
    }
    if (c.messages.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text('Belum ada pesan. Sapa $name untuk memulai percakapan.',
              textAlign: TextAlign.center, style: const TextStyle(color: AppColors.gray, height: 1.5)),
        ),
      );
    }

    final msgs = c.messages;
    return ListView.builder(
      controller: _scroll,
      reverse: true,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      itemCount: msgs.length + (c.loadingMore ? 1 : 0),
      itemBuilder: (context, i) {
        if (i >= msgs.length) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4))),
          );
        }
        final m = msgs[i];
        final older = i + 1 < msgs.length ? msgs[i + 1] : null;
        final showDay = m.sentAt != null && (older == null || older.sentAt == null || !isSameDay(m.sentAt!, older.sentAt!));
        return Column(
          key: ValueKey(m.id),
          children: [
            if (showDay) _DayChip(label: chatDayLabel(m.sentAt!)),
            _Bubble(
              message: m,
              mine: m.senderId == c.myId,
              otherName: (c.info?.isGroup ?? false) ? (c.info!.nameOf(m.replySenderId) ?? 'Anggota') : (c.info?.displayName ?? ''),
              showSender: (c.info?.isGroup ?? false) && m.senderId != c.myId,
              onLongPress: () => _showActions(m),
              onTap: m.state == SendState.failed ? () => c.retry(m) : null,
            ),
          ],
        );
      },
    );
  }
}

class _DayChip extends StatelessWidget {
  const _DayChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
            decoration: BoxDecoration(color: const Color(0xFFE8EEF7), borderRadius: BorderRadius.circular(14)),
            child: Text(label, style: const TextStyle(color: AppColors.gray, fontSize: 12.5, fontWeight: FontWeight.w500)),
          ),
        ),
      );
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message, required this.mine, required this.otherName, required this.onLongPress, this.onTap, this.showSender = false});

  final ChatMessage message;
  final bool mine;
  final String otherName;
  final bool showSender;
  final VoidCallback onLongPress;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final m = message;
    if (m.type == 'system') {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 24),
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(color: const Color(0xFFE2E8F0), borderRadius: BorderRadius.circular(12)),
            child: Text(m.body ?? '', textAlign: TextAlign.center, style: const TextStyle(color: AppColors.gray, fontSize: 12.5, height: 1.3)),
          ),
        ),
      );
    }
    final fg = mine ? Colors.white : AppColors.ink;
    final sub = mine ? const Color(0xCCFFFFFF) : AppColors.muted;
    final queued = m.queued && m.state == SendState.failed;
    final failed = m.state == SendState.failed && !queued;

    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Material(
            color: mine ? AppColors.blue : Colors.white,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(20),
              topRight: const Radius.circular(20),
              bottomLeft: Radius.circular(mine ? 20 : 6),
              bottomRight: Radius.circular(mine ? 6 : 20),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: onTap,
              onLongPress: onLongPress,
              child: Container(
                padding: const EdgeInsets.fromLTRB(14, 9, 14, 7),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(20),
                    topRight: const Radius.circular(20),
                    bottomLeft: Radius.circular(mine ? 20 : 6),
                    bottomRight: Radius.circular(mine ? 6 : 20),
                  ),
                  border: mine ? null : Border.all(color: AppColors.line),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (showSender && (m.senderName ?? '').isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 3),
                        child: Text(m.senderName!, style: const TextStyle(color: AppColors.blue, fontSize: 12.5, fontWeight: FontWeight.w700)),
                      ),
                    if (m.replyToId != null) _Quote(message: m, mine: mine, otherName: otherName),
                    for (final a in m.attachments) AttachmentView(attachment: a, color: fg, mine: mine),
                    if ((m.body ?? '').isNotEmpty) Text(m.body!, style: TextStyle(color: fg, fontSize: 15.5, height: 1.35)),
                    const SizedBox(height: 3),
                    if (queued)
                      Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.schedule_rounded, size: 14, color: sub),
                        const SizedBox(width: 4),
                        Text('Menunggu koneksi...', style: TextStyle(color: sub, fontSize: 11.5)),
                      ])
                    else if (failed)
                      Row(mainAxisSize: MainAxisSize.min, children: const [
                        Icon(Icons.error_outline_rounded, size: 14, color: Color(0xFFFECACA)),
                        SizedBox(width: 4),
                        Text('Gagal dikirim. Ketuk untuk coba lagi', style: TextStyle(color: Color(0xFFFECACA), fontSize: 11.5)),
                      ])
                    else
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          if (m.sentAt != null) Text(clockTime(m.sentAt!), style: TextStyle(color: sub, fontSize: 11.5)),
                          if (mine) ...[
                            const SizedBox(width: 4),
                            ReadTicks(
                              read: m.readByOther,
                              sending: m.state == SendState.sending,
                              color: sub,
                            ),
                          ],
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Kutipan pesan yang dibalas di dalam gelembung.
class _Quote extends StatelessWidget {
  const _Quote({required this.message, required this.mine, required this.otherName});

  final ChatMessage message;
  final bool mine;
  final String otherName;

  @override
  Widget build(BuildContext context) {
    final myId = context.read<AuthController>().user!.id;
    final who = message.replySenderId == myId ? 'Kamu' : otherName;
    final body = (message.replyBody ?? '').trim();
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
      decoration: BoxDecoration(
        color: mine ? const Color(0x26FFFFFF) : const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(10),
        border: Border(left: BorderSide(color: mine ? Colors.white : AppColors.blue, width: 3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(who, style: TextStyle(color: mine ? Colors.white : AppColors.blue, fontSize: 12, fontWeight: FontWeight.w700)),
          Text(body.isEmpty ? 'Pesan' : body,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: mine ? const Color(0xE6FFFFFF) : AppColors.gray, fontSize: 13)),
        ],
      ),
    );
  }
}

class _ReplyBar extends StatelessWidget {
  const _ReplyBar({required this.message, required this.c});

  final ChatMessage message;
  final ChatRoomController c;

  @override
  Widget build(BuildContext context) {
    final who = message.senderId == c.myId
        ? 'Kamu'
        : ((c.info?.isGroup ?? false) ? (message.senderName ?? c.info?.nameOf(message.senderId) ?? 'Anggota') : (c.info?.displayName ?? ''));
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
      child: Row(
        children: [
          Container(width: 3, height: 36, color: AppColors.blue),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Membalas $who', style: const TextStyle(color: AppColors.blue, fontSize: 12.5, fontWeight: FontWeight.w700)),
                Text(message.preview, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.gray, fontSize: 13.5)),
              ],
            ),
          ),
          IconButton(onPressed: () => c.setReplyTo(null), icon: const Icon(Icons.close_rounded, color: AppColors.gray)),
        ],
      ),
    );
  }
}

class _InputBar extends StatelessWidget {
  const _InputBar({
    required this.controller,
    required this.focus,
    required this.hasText,
    required this.onChanged,
    required this.onSend,
    required this.onAttach,
  });

  final TextEditingController controller;
  final FocusNode focus;
  final bool hasText;
  final ValueChanged<String> onChanged;
  final VoidCallback onSend;
  final VoidCallback onAttach;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: AppColors.line))),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 10, 10, 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              IconButton(onPressed: onAttach, icon: const Icon(Icons.attach_file_rounded, color: AppColors.gray), tooltip: 'Lampirkan'),
              Expanded(
                child: TextField(
                  controller: controller,
                  focusNode: focus,
                  minLines: 1,
                  maxLines: 5,
                  maxLength: 5000,
                  textCapitalization: TextCapitalization.sentences,
                  onChanged: onChanged,
                  buildCounter: (context, {required currentLength, required isFocused, maxLength}) => null,
                  decoration: InputDecoration(
                    hintText: 'Tulis pesan...',
                    hintStyle: const TextStyle(color: AppColors.muted),
                    filled: true,
                    fillColor: AppColors.bg,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(26), borderSide: const BorderSide(color: AppColors.line)),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(26), borderSide: const BorderSide(color: AppColors.line)),
                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(26), borderSide: const BorderSide(color: AppColors.blue, width: 1.6)),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Material(
                color: hasText ? AppColors.blue : const Color(0xFFBFD3FA),
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: hasText ? onSend : null,
                  child: const SizedBox(width: 46, height: 46, child: Icon(Icons.send_rounded, color: Colors.white, size: 21)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

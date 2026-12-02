import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/file_cache.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../auth/auth_widgets.dart';
import 'ai_controller.dart';
import 'ai_models.dart';
import 'ai_repository.dart';

class AiChatScreen extends StatelessWidget {
  const AiChatScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (c) => AiChatController(AiRepository(c.read<ApiClient>()))..init(),
      child: const _AiChatView(),
    );
  }
}

class _AiChatView extends StatefulWidget {
  const _AiChatView();

  @override
  State<_AiChatView> createState() => _AiChatViewState();
}

class _AiChatViewState extends State<_AiChatView> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  int _lastCount = 0;
  PlatformFile? _file;
  int _fileSize = 0;
  bool _lastSending = false;

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _scrollDown() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
    });
  }

  Future<void> _send(AiChatController c, [String? preset]) async {
    final text = (preset ?? _input.text).trim();
    final file = preset == null ? _file : null;
    if ((text.isEmpty && file == null) || c.sending) return;
    _input.clear();
    setState(() => _file = null);
    final failed = await c.send(text, file: file);
    if (failed != null && mounted) _input.text = failed;
    if (failed != null && file != null && mounted) setState(() => _file = file);
  }

  Future<void> _pickFile() async {
    try {
      final picked = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: aiFileExtensions);
      if (picked.isEmpty || !mounted) return;
      final f = picked.first;
      final size = await f.length() ?? 0;
      if (size > maxUploadBytes) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ukuran berkas maksimal 5 MB.')));
        return;
      }
      setState(() {
        _file = f;
        _fileSize = size;
      });
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Tidak bisa memilih berkas.')));
    }
  }

  void _openHistory(AiChatController c) {
    c.refreshHistory();
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      builder: (_) => ChangeNotifierProvider.value(value: c, child: const _HistorySheet()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<AiChatController>();

    if (c.messages.length != _lastCount || c.sending != _lastSending) {
      _lastCount = c.messages.length;
      _lastSending = c.sending;
      _scrollDown();
    }

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        scrolledUnderElevation: 0,
        leading: IconButton(icon: const Icon(Icons.arrow_back_rounded), onPressed: () => context.pop()),
        titleSpacing: 0,
        title: Row(
          children: [
            const _BotAvatar(size: 36),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('AI Learning Assistant', style: AppTheme.medium(16)),
                  const Text('Asisten belajarmu', style: TextStyle(color: AppColors.gray, fontSize: 12)),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(tooltip: 'Riwayat', icon: const Icon(Icons.history_rounded), onPressed: () => _openHistory(c)),
          IconButton(tooltip: 'Percakapan baru', icon: const Icon(Icons.add_comment_outlined), onPressed: c.sending ? null : c.newChat),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: c.loading
                ? const Center(child: CircularProgressIndicator())
                : c.messages.isEmpty
                    ? _EmptyState(onPick: (t) => _send(c, t))
                    : ListView.builder(
                        controller: _scroll,
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                        itemCount: c.messages.length + (c.sending ? 1 : 0),
                        itemBuilder: (_, i) {
                          if (i == c.messages.length) return const _Typing();
                          return _Bubble(message: c.messages[i]);
                        },
                      ),
          ),
          if (c.error != null)
            Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), child: ErrorBanner(c.error!)),
          _InputBar(
            controller: _input,
            sending: c.sending,
            onSend: () => _send(c),
            file: _file,
            fileSize: _fileSize,
            onAttach: _pickFile,
            onRemoveFile: () => setState(() => _file = null),
          ),
        ],
      ),
    );
  }
}

class _BotAvatar extends StatelessWidget {
  const _BotAvatar({this.size = 32});

  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.sky, AppColors.blue],
          ),
        ),
        child: Icon(Icons.smart_toy_rounded, color: Colors.white, size: size * 0.55),
      );
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onPick});

  final ValueChanged<String> onPick;

  static const _ideas = [
    'Jelaskan konsep REST API dengan contoh sederhana',
    'Buatkan rencana belajar Flutter selama 2 minggu',
    'Apa bedanya SQL dan NoSQL?',
    'Bagaimana cara menyiapkan portofolio untuk magang?',
  ];

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const SizedBox(height: 20),
        const Center(child: _BotAvatar(size: 76)),
        const SizedBox(height: 18),
        Center(child: Text('Halo! Aku AI Learning Assistant', style: AppTheme.heading(20))),
        const SizedBox(height: 8),
        const Text(
          'Tanya konsep, minta rencana belajar, atau minta bantuan memahami error di kodemu.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.gray, height: 1.45),
        ),
        const SizedBox(height: 24),
        for (final idea in _ideas)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () => onPick(idea),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.line),
                ),
                child: Row(
                  children: [
                    Expanded(child: Text(idea, style: const TextStyle(fontWeight: FontWeight.w500))),
                    const Icon(Icons.north_east_rounded, size: 18, color: AppColors.blue),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message});

  final AiMessage message;

  @override
  Widget build(BuildContext context) {
    final maxW = MediaQuery.of(context).size.width * 0.8;

    if (message.isUser) {
      return Align(
        alignment: Alignment.centerRight,
        child: Container(
          constraints: BoxConstraints(maxWidth: maxW),
          margin: const EdgeInsets.only(bottom: 12, left: 40),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: message.pending ? AppColors.sky : AppColors.blue,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(20),
              topRight: Radius.circular(20),
              bottomLeft: Radius.circular(20),
              bottomRight: Radius.circular(6),
            ),
          ),
          child: SelectableText(message.content, style: const TextStyle(color: Colors.white, fontSize: 15.5, height: 1.4)),
        ),
      );
    }

    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 14, right: 24),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _BotAvatar(),
            const SizedBox(width: 8),
            Flexible(
              child: Container(
                constraints: BoxConstraints(maxWidth: maxW),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(6),
                    topRight: Radius.circular(20),
                    bottomLeft: Radius.circular(20),
                    bottomRight: Radius.circular(20),
                  ),
                  border: Border.all(color: AppColors.line),
                ),
                child: _AssistantText(message.content),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Teks jawaban AI. Blok kode (```...```) ditampilkan terpisah dengan latar gelap.
class _AssistantText extends StatelessWidget {
  const _AssistantText(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final parts = text.split('```');
    final children = <Widget>[];

    for (var i = 0; i < parts.length; i++) {
      final part = parts[i];
      if (i.isOdd) {
        final lines = part.split('\n');
        final looksLikeLang = lines.length > 1 && lines.first.trim().length < 20 && !lines.first.contains(' ');
        final code = (looksLikeLang ? lines.sublist(1).join('\n') : part).trim();
        if (code.isEmpty) continue;
        children.add(Container(
          width: double.infinity,
          margin: const EdgeInsets.symmetric(vertical: 6),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: AppColors.ink, borderRadius: BorderRadius.circular(12)),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SelectableText(code,
                style: const TextStyle(fontFamily: 'monospace', color: Color(0xFFE2E8F0), fontSize: 13, height: 1.45)),
          ),
        ));
      } else if (part.trim().isNotEmpty) {
        children.add(SelectableText(part.trim(), style: const TextStyle(fontSize: 15.5, height: 1.5)));
      }
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: children);
  }
}

class _Typing extends StatelessWidget {
  const _Typing();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const _BotAvatar(),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.line),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2.2)),
                  SizedBox(width: 10),
                  Text('AI sedang berpikir...', style: TextStyle(color: AppColors.gray)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InputBar extends StatelessWidget {
  const _InputBar({
    required this.controller,
    required this.sending,
    required this.onSend,
    required this.file,
    required this.fileSize,
    required this.onAttach,
    required this.onRemoveFile,
  });

  final PlatformFile? file;
  final int fileSize;
  final VoidCallback onAttach;
  final VoidCallback onRemoveFile;

  final TextEditingController controller;
  final bool sending;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: AppColors.line))),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 12, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'AI bisa keliru. Periksa kembali jawabannya, dan jangan kirim password atau data pribadi.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.muted, fontSize: 11.5),
              ),
              const SizedBox(height: 8),
              if (file != null)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
                  decoration: BoxDecoration(color: AppColors.pale, borderRadius: BorderRadius.circular(14)),
                  child: Row(children: [
                    const Icon(Icons.insert_drive_file_outlined, size: 20, color: AppColors.blue),
                    const SizedBox(width: 8),
                    Expanded(child: Text('${file!.name} · ${chatFileSize(fileSize)}', maxLines: 1, overflow: TextOverflow.ellipsis)),
                    IconButton(onPressed: sending ? null : onRemoveFile, icon: const Icon(Icons.close_rounded, size: 20)),
                  ]),
                ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  IconButton(
                    onPressed: sending ? null : onAttach,
                    icon: const Icon(Icons.attach_file_rounded, color: AppColors.gray),
                    tooltip: 'Lampirkan foto / PDF',
                  ),
                  Expanded(
                    child: TextField(
                      controller: controller,
                      minLines: 1,
                      maxLines: 5,
                      maxLength: 2000,
                      textCapitalization: TextCapitalization.sentences,
                      buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null,
                      decoration: const InputDecoration(
                        hintText: 'Tulis pertanyaanmu...',
                        contentPadding: EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ValueListenableBuilder<TextEditingValue>(
                    valueListenable: controller,
                    builder: (_, v, __) {
                      final canSend = (v.text.trim().isNotEmpty || file != null) && !sending;
                      return Material(
                        color: canSend ? AppColors.blue : AppColors.line,
                        shape: const CircleBorder(),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: canSend ? onSend : null,
                          child: const SizedBox(
                            width: 48,
                            height: 48,
                            child: Icon(Icons.arrow_upward_rounded, color: Colors.white),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HistorySheet extends StatelessWidget {
  const _HistorySheet();

  @override
  Widget build(BuildContext context) {
    final c = context.watch<AiChatController>();
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.7),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Align(alignment: Alignment.centerLeft, child: Text('Riwayat percakapan', style: AppTheme.heading(18))),
            ),
            if (c.history.isEmpty)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Text('Belum ada percakapan.', style: TextStyle(color: AppColors.gray)),
              )
            else
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final h in c.history)
                      ListTile(
                        selected: h.id == c.conversationId,
                        selectedTileColor: AppColors.pale,
                        title: Text(h.title ?? 'Percakapan baru', maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: Text(timeAgo(h.updatedAt)),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline_rounded),
                          onPressed: () async {
                            final sure = await showDialog<bool>(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                title: const Text('Hapus percakapan?'),
                                content: const Text('Percakapan ini akan dihapus permanen.'),
                                actions: [
                                  TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
                                  TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Hapus')),
                                ],
                              ),
                            );
                            if (sure == true) await c.deleteConversation(h.id);
                          },
                        ),
                        onTap: () {
                          Navigator.pop(context);
                          c.open(h.id);
                        },
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

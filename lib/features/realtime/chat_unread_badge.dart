import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'chat_unread_store.dart';

/// Membungkus ikon (mis. ikon tab Chat) dengan angka total pesan belum dibaca.
class ChatUnreadBadge extends StatelessWidget {
  const ChatUnreadBadge({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final n = context.watch<ChatUnreadStore>().total;
    return Badge(
      isLabelVisible: n > 0,
      label: Text(n > 99 ? '99+' : '$n'),
      child: child,
    );
  }
}

/// Angka belum dibaca untuk satu baris percakapan di daftar chat.
class ConversationUnreadPill extends StatelessWidget {
  const ConversationUnreadPill({super.key, required this.conversationId});

  final int conversationId;

  @override
  Widget build(BuildContext context) {
    final n = context.select<ChatUnreadStore, int>((s) => s.unreadOf(conversationId));
    if (n <= 0) return const SizedBox.shrink();
    return Container(
      constraints: const BoxConstraints(minWidth: 22),
      height: 22,
      padding: const EdgeInsets.symmetric(horizontal: 7),
      alignment: Alignment.center,
      decoration: BoxDecoration(color: const Color(0xFF2563EB), borderRadius: BorderRadius.circular(11)),
      child: Text(n > 99 ? '99+' : '$n',
          style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
    );
  }
}

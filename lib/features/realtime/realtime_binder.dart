import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../auth/auth_controller.dart';
import 'chat_unread_store.dart';
import 'realtime_client.dart';

/// Menyalakan koneksi realtime saat pengguna login dan mematikannya saat logout.
/// Dipasang sekali di MaterialApp.router(builder: ...).
class RealtimeBinder extends StatefulWidget {
  const RealtimeBinder({super.key, required this.child});

  final Widget child;

  @override
  State<RealtimeBinder> createState() => _RealtimeBinderState();
}

class _RealtimeBinderState extends State<RealtimeBinder> {
  int? _lastUserId;

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final rt = context.read<RealtimeClient>();
    final unread = context.read<ChatUnreadStore>();

    final uid = auth.status == AuthStatus.authenticated ? auth.user?.id : null;
    if (uid != _lastUserId) {
      _lastUserId = uid;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (uid != null) {
          rt.start(uid);
          unread.refresh();
        } else {
          rt.stop();
          unread.clear();
        }
      });
    }
    return widget.child;
  }
}

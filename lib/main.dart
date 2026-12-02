import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'core/api_client.dart';
import 'core/app_refresh.dart';
import 'core/theme.dart';
import 'core/token_storage.dart';
import 'features/auth/auth_controller.dart';
import 'router.dart';
import 'widgets/offline_banner.dart';
import 'widgets/app_lock_gate.dart';
import 'features/realtime/chat_unread_store.dart';
import 'features/realtime/realtime_binder.dart';
import 'features/realtime/realtime_client.dart';
import 'core/push_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MindHubApp());
}

class MindHubApp extends StatefulWidget {
  const MindHubApp({super.key});

  @override
  State<MindHubApp> createState() => _MindHubAppState();
}

class _MindHubAppState extends State<MindHubApp> {
  late final TokenStorage _tokens;
  late final ApiClient _api;
  late final AuthController _auth;
  late final GoRouter _router;
  final AppRefresh _refresh = AppRefresh();

  @override
  void initState() {
    super.initState();
    _tokens = TokenStorage();
    _api = ApiClient(_tokens);
    _auth = AuthController(_api, _tokens);
    _router = buildRouter(_auth);
    PushService.instance.attachRouter(_router);
    _auth.restore();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<ApiClient>.value(value: _api),
        ChangeNotifierProvider<AppRefresh>.value(value: _refresh),
        ChangeNotifierProvider<AuthController>.value(value: _auth),
        Provider<RealtimeClient>(
          create: (c) => RealtimeClient(c.read<ApiClient>()),
        ),
        ChangeNotifierProvider<ChatUnreadStore>(
          create: (c) =>
              ChatUnreadStore(c.read<ApiClient>(), c.read<RealtimeClient>()),
        ),
      ],
      child: MaterialApp.router(
        title: 'MIND-HUB',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        routerConfig: _router,
        builder: (context, child) => RealtimeBinder(
          child: AppLockGate(
            child: OfflineBanner(child: child ?? const SizedBox.shrink()),
          ),
        ),
      ),
    );
  }
}

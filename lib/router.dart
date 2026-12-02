import 'package:go_router/go_router.dart';

import 'features/auth/auth_controller.dart';
import 'features/auth/login_screen.dart';
import 'features/auth/register_screen.dart';
import 'features/auth/welcome_screen.dart';
import 'features/chat/chat_room_screen.dart';
import 'features/chat/create_group_screen.dart';
import 'features/chat/group_info_screen.dart';
import 'features/chat/new_chat_screen.dart';
import 'features/community/community_create_screen.dart';
import 'features/community/community_detail_screen.dart';
import 'features/community/community_post_screen.dart';
import 'features/home/post_detail_screen.dart';
import 'features/learn/field_screen.dart';
import 'features/learn/history_screen.dart';
import 'features/learn/roadmap_screen.dart';
import 'features/notifications/notifications_screen.dart';
import 'features/profile/bookmarks_screen.dart';
import 'features/profile/profile_edit_screen.dart';
import 'features/shell/main_shell.dart';
import 'features/ai/ai_chat_screen.dart';
import 'features/vault/vault_screen.dart';
import 'features/vault/security_screen.dart';
import 'features/chat/admin_groups_screen.dart';
import 'features/portfolio/portfolio_screen.dart';
import 'features/account/account_security_screen.dart';

GoRouter buildRouter(AuthController auth) {
  const authRoutes = {'/welcome', '/login', '/register'};

  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: auth,
    redirect: (context, state) {
      final loc = state.matchedLocation;

      switch (auth.status) {
        case AuthStatus.unknown:
          return loc == '/splash' ? null : '/splash';
        case AuthStatus.unauthenticated:
          // Get Started hanya untuk pembukaan pertama di HP ini; setelah itu langsung ke Login.
          if (auth.welcomeSeen && loc == '/welcome') return '/login';
          if (authRoutes.contains(loc)) return null;
          return auth.welcomeSeen ? '/login' : '/welcome';
        case AuthStatus.authenticated:
          return (authRoutes.contains(loc) || loc == '/splash')
              ? '/home'
              : null;
      }
    },
    routes: [
      GoRoute(
        path: '/splash',
        builder: (c, s) => const WelcomeScreen(loading: true),
      ),
      GoRoute(path: '/welcome', builder: (c, s) => const WelcomeScreen()),
      GoRoute(path: '/login', builder: (c, s) => const LoginScreen()),
      GoRoute(path: '/register', builder: (c, s) => const RegisterScreen()),
      GoRoute(path: '/home', builder: (c, s) => const MainShell()),
      GoRoute(
        path: '/notifications',
        builder: (c, s) => const NotificationsScreen(),
      ),
      GoRoute(
        path: '/communities/:id',
        builder: (c, s) => CommunityDetailScreen(
          communityId: int.parse(s.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: '/community-posts/:id',
        builder: (c, s) =>
            CommunityPostScreen(postId: int.parse(s.pathParameters['id']!)),
      ),
      GoRoute(
        path: '/community-new',
        builder: (c, s) => CommunityCreateScreen(
          initialCommunityId: int.tryParse(
            s.uri.queryParameters['community'] ?? '',
          ),
        ),
      ),
      // '/chat/new' dan '/chat/new-group' harus sebelum '/chat/:id'
      GoRoute(path: '/chat/new', builder: (c, s) => const NewChatScreen()),
      GoRoute(
        path: '/chat/new-group',
        builder: (c, s) => const CreateGroupScreen(),
      ),
      GoRoute(
        path: '/chat/:id',
        builder: (c, s) =>
            ChatRoomScreen(conversationId: int.parse(s.pathParameters['id']!)),
      ),
      GoRoute(
        path: '/chat/:id/info',
        builder: (c, s) =>
            GroupInfoScreen(conversationId: int.parse(s.pathParameters['id']!)),
      ),
      GoRoute(
        path: '/profile/edit',
        builder: (c, s) => const ProfileEditScreen(),
      ),
      GoRoute(
        path: '/profile/bookmarks',
        builder: (c, s) => const BookmarksScreen(),
      ),
      GoRoute(
        path: '/profile/account-security',
        builder: (context, state) => const AccountSecurityScreen(),
      ),
      GoRoute(
        path: '/profile/portfolio',
        builder: (context, state) => const PortfolioScreen(),
      ),

      GoRoute(path: '/profile/vault', builder: (c, s) => const VaultScreen()),
      GoRoute(
        path: '/profile/security',
        builder: (c, s) => const SecurityScreen(),
      ),

      GoRoute(path: '/class/history', builder: (c, s) => const HistoryScreen()),
      GoRoute(
        path: '/class/fields/:id',
        builder: (c, s) =>
            FieldScreen(fieldId: int.parse(s.pathParameters['id']!)),
      ),
      GoRoute(
        path: '/class/roadmaps/:id',
        builder: (c, s) =>
            RoadmapScreen(roadmapId: int.parse(s.pathParameters['id']!)),
      ),
      GoRoute(
        path: '/posts/:id',
        builder: (c, s) =>
            PostDetailScreen(postId: int.parse(s.pathParameters['id']!)),
      ),
      GoRoute(path: '/ai', builder: (c, s) => const AiChatScreen()),
      GoRoute(
        path: '/admin/groups',
        builder: (c, s) => const AdminGroupsScreen(),
      ),
    ],
  );
}

import 'package:flutter/material.dart';

import '../chat/chat_screen.dart';
import '../home/home_screen.dart';
import '../community/community_screen.dart';
import '../learn/learn_screen.dart';
import '../profile/profile_screen.dart';
import '../realtime/chat_unread_badge.dart';

/// Kerangka 5 tab sesuai desain.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: [
          const HomeScreen(),
          const LearnScreen(),
          const CommunityScreen(),
          ChatScreen(active: _index == 3),
          ProfileScreen(active: _index == 4),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.menu_book_outlined),
            selectedIcon: Icon(Icons.menu_book_rounded),
            label: 'Class',
          ),
          NavigationDestination(
            icon: Icon(Icons.groups_outlined),
            selectedIcon: Icon(Icons.groups_rounded),
            label: 'Community',
          ),
          NavigationDestination(
            icon: ChatUnreadBadge(
              child: Icon(Icons.chat_bubble_outline_rounded),
            ),
            selectedIcon: ChatUnreadBadge(
              child: Icon(Icons.chat_bubble_rounded),
            ),
            label: 'Chat',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}

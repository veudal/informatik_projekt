import 'package:flutter/material.dart';
import 'package:informatik_projekt/screens/settings/settings_screen.dart';

import 'home/home_screen.dart';
import 'notifications/notifications_screen.dart';
import 'goals/goals_screen.dart';
import 'tasks/tasks_screen.dart';
import '../services/task_store.dart';
import '../widgets/wheel_switch.dart';

class MainNavigation extends StatefulWidget {
  const MainNavigation({super.key});

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  int _selectedIndex = 0;

  /// Wird bei jedem Wechsel auf den Home-Tab erhöht, damit Home die
  /// Kontostände neu lädt (der IndexedStack hält den Screen sonst mit
  /// den beim Start geladenen Daten am Leben).
  final ValueNotifier<int> _homeRefresh = ValueNotifier(0);

  /// Lädt die Benachrichtigungen beim Wechsel auf deren Tab neu.
  final ValueNotifier<int> _notificationsRefresh = ValueNotifier(0);

  /// Anzahl ungelesener Benachrichtigungen für das Badge.
  final ValueNotifier<int> _unreadNotifications = ValueNotifier(0);

  late final List<Widget> _screens = [
    HomeScreen(refreshSignal: _homeRefresh),
    const TasksScreen(),
    const SavingsScreen(),
    NotificationsScreen(
      refreshSignal: _notificationsRefresh,
      unreadCount: _unreadNotifications,
    ),
    const SettingsScreen(),
  ];

  @override
  void dispose() {
    _homeRefresh.dispose();
    _notificationsRefresh.dispose();
    _unreadNotifications.dispose();
    super.dispose();
  }

  Widget _notificationIcon(IconData icon) => ValueListenableBuilder<int>(
    valueListenable: _unreadNotifications,
    builder: (_, count, _) => Badge(
      isLabelVisible: count > 0,
      label: Text(count > 99 ? '99+' : '$count'),
      child: Icon(icon),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _selectedIndex, children: _screens),
      bottomNavigationBar: WheelSwitch(
        index: _selectedIndex,
        count: _screens.length,
        onChanged: _select,
        child: NavigationBar(
          selectedIndex: _selectedIndex,
          onDestinationSelected: _select,
          labelBehavior: NavigationDestinationLabelBehavior.alwaysHide,
          destinations: [
            const NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home),
              label: 'Home',
              tooltip: '',
            ),
            const NavigationDestination(
              icon: Icon(Icons.assignment_outlined),
              selectedIcon: Icon(Icons.assignment),
              label: 'Aufgaben',
              tooltip: '',
            ),
            const NavigationDestination(
              icon: Icon(Icons.savings_outlined),
              selectedIcon: Icon(Icons.savings),
              label: 'Ziele',
              tooltip: '',
            ),
            NavigationDestination(
              icon: _notificationIcon(Icons.notifications_outlined),
              selectedIcon: _notificationIcon(Icons.notifications),
              label: 'Benachrichtigungen',
              tooltip: '',
            ),
            const NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person),
              label: 'Profil',
              tooltip: '',
            ),
          ],
        ),
      ),
    );
  }

  void _select(int index) {
    if (index == 0) _homeRefresh.value++;
    if (index == 1) TaskStore.instance.load();
    if (index == 3) _notificationsRefresh.value++;
    setState(() {
      _selectedIndex = index;
    });
  }
}

import 'package:flutter/material.dart';
import 'package:informatik_projekt/screens/settings/settings_screen.dart';

import 'home/home_screen.dart';
import 'notifications/notifications_screen.dart';
import 'goals/goals_screen.dart';
import 'tasks/tasks_screen.dart';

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

  late final List<Widget> _screens = [
    HomeScreen(refreshSignal: _homeRefresh),
    const TasksScreen(),
    const SavingsScreen(),
    const NotificationsScreen(),
    const SettingsScreen(),
  ];

  @override
  void dispose() {
    _homeRefresh.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _selectedIndex, children: _screens),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          if (index == 0) _homeRefresh.value++;
          setState(() {
            _selectedIndex = index;
          });
        },
        labelBehavior: NavigationDestinationLabelBehavior.alwaysHide,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
            tooltip: '',
          ),
          NavigationDestination(
            icon: Icon(Icons.assignment_outlined),
            selectedIcon: Icon(Icons.assignment),
            label: 'Aufgaben',
            tooltip: '',
          ),
          NavigationDestination(
            icon: Icon(Icons.savings_outlined),
            selectedIcon: Icon(Icons.savings),
            label: 'Ziele',
            tooltip: '',
          ),
          NavigationDestination(
            icon: Icon(Icons.notifications_outlined),
            selectedIcon: Icon(Icons.notifications),
            label: 'Benachrichtigungen',
            tooltip: '',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profil',
            tooltip: '',
          ),
        ],
      ),
    );
  }
}

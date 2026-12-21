import 'package:flutter/material.dart';

import 'shopping_list_tab.dart';
import 'task_list.dart';
import 'task_history_screen.dart';
import '../../widgets/wheel_switch.dart';

class TasksScreen extends StatelessWidget {
  const TasksScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Aufgaben'),
          actions: [
            IconButton(
              tooltip: 'Verlauf',
              icon: const Icon(Icons.history_rounded),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const TaskHistoryScreen()),
              ),
            ),
          ],
          bottom: const WheelTabBar(
            tabBar: TabBar(
              tabs: [
                Tab(text: 'Aufgaben'),
                Tab(text: 'Einkaufsliste'),
              ],
            ),
          ),
        ),
        body: const TabBarView(children: [TaskList(), ShoppingListTab()]),
      ),
    );
  }
}

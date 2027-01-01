import 'package:flutter/material.dart';
import 'package:informatik_projekt/services/exceptions/session_expired_exception.dart';

import '../../models/app_notification.dart';
import '../../services/api_service.dart';

/// Benachrichtigungen des angemeldeten Benutzers, aufgeteilt in
/// "Ungelesen" und "Gelesen". Wird eine Nachricht geöffnet, gilt sie als
/// gelesen und wandert in den Tab "Gelesen".
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key, this.refreshSignal, this.unreadCount, this.api});

  /// Wird beim Wechsel auf diesen Tab erhöht, damit neu geladen wird.
  final ValueNotifier<int>? refreshSignal;

  /// Anzahl ungelesener Nachrichten (für das Badge in der Navigation).
  final ValueNotifier<int>? unreadCount;

  /// Nur für Tests: ersetzt das echte Backend.
  final ApiService? api;

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  late final _api = widget.api ?? ApiService();

  List<AppNotification> _notifications = [];
  bool _loading = true;
  String? _error;

  List<AppNotification> get _unread =>
      _notifications.where((n) => !n.isRead).toList();
  List<AppNotification> get _read =>
      _notifications.where((n) => n.isRead).toList();

  @override
  void initState() {
    super.initState();
    widget.refreshSignal?.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    widget.refreshSignal?.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final notifications = await _api.getNotifications();
      if (!mounted) return;
      setState(() {
        _notifications = notifications;
        _error = null;
        _loading = false;
      });
      _publishUnreadCount();
    } on SessionExpiredException {
      if (!mounted) return;
      setState(() {
        _error = 'Deine Sitzung ist abgelaufen. Bitte melde dich neu an.';
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Benachrichtigungen konnten nicht geladen werden.';
        _loading = false;
      });
    }
  }

  void _publishUnreadCount() {
    widget.unreadCount?.value = _unread.length;
  }

  Future<void> _markAllRead() async {
    // Sofort anzeigen; klappt es nicht, kommt der echte Stand zurück.
    setState(() {
      _notifications = [
        for (final n in _notifications) n.isRead ? n : n.markedAsRead(),
      ];
    });
    _publishUnreadCount();
    try {
      await _api.markAllNotificationsRead();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Konnte nicht alle als gelesen markieren.'),
        ),
      );
      await _load();
    }
  }

  Future<void> _open(AppNotification notification) async {
    if (!notification.isRead) {
      // Sofort lokal als gelesen markieren, das Backend folgt im Hintergrund
      setState(() {
        _notifications = [
          for (final n in _notifications)
            n.id == notification.id ? n.markedAsRead() : n,
        ];
      });
      _publishUnreadCount();
      _api.markNotificationRead(notification.id).catchError((_) {});
    }

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => NotificationDetailScreen(notification: notification),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final unreadCount = _unread.length;
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Benachrichtigungen'),
          actions: [
            if (unreadCount > 0)
              TextButton.icon(
                onPressed: _markAllRead,
                icon: const Icon(Icons.done_all_rounded),
                label: const Text('Alle gelesen'),
              ),
          ],
          bottom: TabBar(
            tabs: [
              Tab(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Ungelesen'),
                    if (unreadCount > 0) ...[
                      const SizedBox(width: 6),
                      Badge(label: Text('$unreadCount')),
                    ],
                  ],
                ),
              ),
              const Tab(text: 'Gelesen'),
            ],
          ),
        ),
        body: _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              TextButton(
                onPressed: () {
                  setState(() => _loading = true);
                  _load();
                },
                child: const Text('Erneut versuchen'),
              ),
            ],
          ),
        ),
      );
    }
    return TabBarView(
      children: [
        _NotificationList(
          notifications: _unread,
          emptyText: 'Keine ungelesenen Benachrichtigungen',
          onRefresh: _load,
          onTap: _open,
        ),
        _NotificationList(
          notifications: _read,
          emptyText: 'Noch keine gelesenen Benachrichtigungen',
          onRefresh: _load,
          onTap: _open,
        ),
      ],
    );
  }
}

class _NotificationList extends StatelessWidget {
  const _NotificationList({
    required this.notifications,
    required this.emptyText,
    required this.onRefresh,
    required this.onTap,
  });

  final List<AppNotification> notifications;
  final String emptyText;
  final Future<void> Function() onRefresh;
  final void Function(AppNotification) onTap;

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: notifications.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                const SizedBox(height: 120),
                Icon(
                  Icons.notifications_none,
                  size: 48,
                  color: Theme.of(context).colorScheme.outline,
                ),
                const SizedBox(height: 12),
                Text(emptyText, textAlign: TextAlign.center),
              ],
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              itemCount: notifications.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, i) => _NotificationTile(
                notification: notifications[i],
                onTap: () => onTap(notifications[i]),
              ),
            ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.notification, required this.onTap});

  final AppNotification notification;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final unread = !notification.isRead;
    return Card(
      elevation: 0,
      color: unread ? scheme.primaryContainer : scheme.surfaceContainerHighest,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        leading: Icon(
          Icons.notifications_outlined,
          color: unread ? scheme.primary : scheme.outline,
        ),
        title: Text(
          notification.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontWeight: unread ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
        subtitle: notification.createdAt != null
            ? Text(formatNotificationDate(notification.createdAt!))
            : null,
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}

/// Vollansicht einer einzelnen Benachrichtigung.
class NotificationDetailScreen extends StatelessWidget {
  const NotificationDetailScreen({super.key, required this.notification});

  final AppNotification notification;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Benachrichtigung')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Row(
            children: [
              Icon(
                Icons.notifications_outlined,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  notification.title,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          if (notification.createdAt != null) ...[
            const SizedBox(height: 8),
            Text(
              formatNotificationDate(notification.createdAt!),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.outline,
              ),
            ),
          ],
          const Divider(height: 32),
          Text(notification.body, style: theme.textTheme.bodyLarge),
        ],
      ),
    );
  }
}

String formatNotificationDate(DateTime d) {
  String two(int v) => v.toString().padLeft(2, '0');
  return '${two(d.day)}.${two(d.month)}.${d.year}, '
      '${two(d.hour)}:${two(d.minute)} Uhr';
}

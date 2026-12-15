import 'package:flutter/material.dart';
import '../../shared/widgets/glass_components.dart';
import '../../core/services/demo_service.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/widgets/list_state.dart';

class NotificationsScreen extends StatefulWidget {
  final DemoService? service;

  const NotificationsScreen({super.key, this.service});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  late final DemoService _service = widget.service ?? DemoService();
  List<DemoNotification> _notifications = [];
  bool _loading = true;
  String? _error;
  String _filter = 'সব';
  static const _filters = [
    ('সব', 'সব'),
    ('অ্যাপয়েন্টমেন্ট', 'appointment'),
    ('SOS', 'sos'),
    ('স্টক', 'stock'),
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await _service.getNotifications();
      if (!mounted) return;
      setState(() => _notifications = items);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'নোটিফিকেশন লোড করা যায়নি');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _markRead(DemoNotification notification) async {
    try {
      await _service.markNotificationRead(notification.id);
      if (!mounted) return;
      setState(() {
        _notifications = _notifications
            .map(
              (item) => item.id == notification.id
                  ? DemoNotification(
                      id: item.id,
                      title: item.title,
                      message: item.message,
                      category: item.category,
                      timeLabel: item.timeLabel,
                      isRead: true,
                    )
                  : item,
            )
            .toList();
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('নোটিফিকেশন পড়া হিসেবে চিহ্নিত করা যায়নি')),
      );
    }
  }

  Future<void> _markAllRead() async {
    try {
      await _service.markAllNotificationsRead();
      if (!mounted) return;
      setState(() {
        _notifications = _notifications
            .map(
              (item) => DemoNotification(
                id: item.id,
                title: item.title,
                message: item.message,
                category: item.category,
                timeLabel: item.timeLabel,
                isRead: true,
              ),
            )
            .toList();
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('সব নোটিফিকেশন পড়া যায়নি')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filter == 'সব'
        ? _notifications
        : _notifications.where((item) => item.category == _filter).toList();
    return Scaffold(
      appBar: AppBar(
        leading: const HealthBridgeBackButton(),
        title: const Text('নোটিফিকেশন / Notifications'),
        actions: [
          TextButton(
            onPressed: _notifications.any((item) => !item.isRead)
                ? _markAllRead
                : null,
            child: const Text('সব পড়ুন / Mark all read'),
          ),
        ],
      ),
      body: Column(
        children: [
          const Padding(
            padding: EdgeInsets.all(8),
            child: Text(
              'নমুনা ডেটা · Sample data',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ),
          Wrap(
            spacing: 8,
            children: _filters
                .map(
                  (filter) => ChoiceChip(
                    label: Text(filter.$1),
                    selected: _filter == filter.$2,
                    onSelected: (_) => setState(() => _filter = filter.$2),
                  ),
                )
                .toList(),
          ),
          Expanded(
            child: ListStateView(
              loading: _loading,
              error: _error,
              isEmpty: !_loading && _error == null && filtered.isEmpty,
              onRetry: _load,
              emptyMessage: 'কোন নোটিফিকেশন নেই',
              child: ListView.builder(
                padding: const EdgeInsets.all(12),
                itemCount: filtered.length,
                itemBuilder: (_, index) {
                  final item = filtered[index];
                  return Card(
                    child: ListTile(
                      leading: Icon(
                        switch (item.category) {
                          'appointment' => Icons.event_available,
                          'sos' => Icons.emergency,
                          'stock' => Icons.inventory_2_outlined,
                          _ => Icons.health_and_safety,
                        },
                        color: AppColors.primary,
                      ),
                      title: Text(item.title),
                      subtitle: Text('${item.message}\n${item.timeLabel}'),
                      isThreeLine: true,
                      trailing: IconButton(
                        tooltip: item.isRead
                            ? 'পড়া হয়েছে'
                            : 'পড়া হিসেবে চিহ্নিত করুন',
                        onPressed: item.isRead ? null : () => _markRead(item),
                        icon: Icon(
                          item.isRead
                              ? Icons.mark_email_read_outlined
                              : Icons.mark_email_unread_outlined,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import '../../shared/widgets/glass_components.dart';
import '../../core/services/demo_service.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/widgets/list_state.dart';
import '../../shared/localization/tr.dart';
import '../prescriptions/prescriptions_screen.dart';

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
  String _filter = 'all';
  static List<(String, String)> get _filters => [
        (tr('সব', 'All'), 'all'),
        (tr('অ্যাপয়েন্টমেন্ট', 'Appointments'), 'appointment'),
        (tr('প্রেসক্রিপশন', 'Prescriptions'), 'prescription'),
        ('SOS', 'sos'),
        (tr('স্টক', 'Stock'), 'stock'),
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
      setState(() => _error =
          tr('নোটিফিকেশন লোড করা যায়নি', 'Could not load notifications'));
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
        SnackBar(
            content: Text(tr('নোটিফিকেশন পড়া হিসেবে চিহ্নিত করা যায়নি',
                'Could not mark the notification as read'))),
      );
    }
  }

  void _openPrescriptions(DemoNotification item) {
    if (!item.isRead) _markRead(item);
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const PrescriptionsScreen()),
    );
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
        SnackBar(
            content: Text(
                tr('সব নোটিফিকেশন পড়া যায়নি', 'Could not mark all as read'))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filter == 'all'
        ? _notifications
        : _notifications.where((item) => item.category == _filter).toList();
    return Scaffold(
      appBar: AppBar(
        leading: const HealthBridgeBackButton(),
        title: Text(tr('নোটিফিকেশন', 'Notifications')),
        actions: [
          TextButton(
            onPressed: _notifications.any((item) => !item.isRead)
                ? _markAllRead
                : null,
            child: Text(tr('সব পড়ুন', 'Mark all read')),
          ),
        ],
      ),
      body: Column(
        children: [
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
              emptyMessage: tr('কোন নোটিফিকেশন নেই', 'No notifications'),
              child: ListView.builder(
                padding: const EdgeInsets.all(12),
                itemCount: filtered.length,
                itemBuilder: (_, index) {
                  final item = filtered[index];
                  return Card(
                    child: ListTile(
                      onTap: item.category == 'prescription'
                          ? () => _openPrescriptions(item)
                          : null,
                      leading: Icon(
                        switch (item.category) {
                          'appointment' => Icons.event_available,
                          'prescription' => Icons.medical_information_outlined,
                          'sos' => Icons.emergency,
                          'stock' => Icons.inventory_2_outlined,
                          _ => Icons.health_and_safety,
                        },
                        color: AppColors.accentOn(context),
                      ),
                      title: Text(serverText(item.title)),
                      subtitle: Text(
                        '${serverText(item.message)}\n'
                        '${serverText(item.timeLabel)}',
                      ),
                      isThreeLine: true,
                      trailing: IconButton(
                        tooltip: item.isRead
                            ? tr('পড়া হয়েছে', 'Read')
                            : tr('পড়া হিসেবে চিহ্নিত করুন', 'Mark as read'),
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

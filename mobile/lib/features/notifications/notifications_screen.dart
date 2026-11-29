import 'package:flutter/material.dart';
import '../../core/services/demo_service.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/widgets/list_state.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final DemoService _service = DemoService();
  List<DemoNotification> _notifications = [];
  bool _loading = true;
  String? _error;
  String _filter = 'সব';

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

  @override
  Widget build(BuildContext context) {
    final filtered = _filter == 'সব'
        ? _notifications
        : _notifications
            .where((item) =>
                item.category ==
                (_filter == 'অ্যাপয়েন্টমেন্ট' ? 'appointment' : 'health'))
            .toList();
    return Scaffold(
      appBar: AppBar(title: const Text('নোটিফিকেশন')),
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
            children: ['সব', 'অ্যাপয়েন্টমেন্ট', 'স্বাস্থ্য']
                .map((filter) => ChoiceChip(
                      label: Text(filter),
                      selected: _filter == filter,
                      onSelected: (_) => setState(() => _filter = filter),
                    ))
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
                        item.category == 'appointment'
                            ? Icons.event_available
                            : Icons.health_and_safety,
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

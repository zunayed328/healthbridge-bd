import 'package:flutter/material.dart';

import '../../core/services/health_chat_service.dart';
import '../../core/utils/api_error_message.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/widgets/glass_components.dart';
import '../../shared/widgets/list_state.dart';
import '../../shared/widgets/responsive_layout.dart';
import '../../shared/localization/tr.dart';

/// Saved chats. Returns the id of the chosen one.
class ChatHistoryScreen extends StatefulWidget {
  final HealthChatService service;

  /// Told about every deleted chat, or null when all of them were deleted.
  final ValueChanged<String?> onDeleted;

  const ChatHistoryScreen({
    super.key,
    required this.service,
    required this.onDeleted,
  });

  @override
  State<ChatHistoryScreen> createState() => _ChatHistoryScreenState();
}

class _ChatHistoryScreenState extends State<ChatHistoryScreen> {
  List<Map<String, dynamic>> _chats = [];
  bool _loading = true;
  String? _error;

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
      final chats = await widget.service.getChats();
      if (!mounted) return;
      setState(() {
        _chats = chats;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = ApiErrorMessage.clean(
          error,
          fallback: tr('আগের চ্যাট লোড করা যায়নি', 'Could not load chats'),
        );
        _loading = false;
      });
    }
  }

  Future<void> _delete({String? id}) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          id == null
              ? tr('সব চ্যাট মুছবেন?', 'Delete all chats?')
              : tr('চ্যাটটি মুছবেন?', 'Delete this chat?'),
        ),
        content: Text(
          tr('মুছলে আর ফেরত আনা যাবে না।', 'This cannot be undone.'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(tr('বাতিল', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(tr('মুছুন', 'Delete')),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      if (id == null) {
        await widget.service.deleteAllChats();
      } else {
        await widget.service.deleteChat(id);
      }
      widget.onDeleted(id);
      if (!mounted) return;
      setState(() {
        _chats =
            id == null ? [] : _chats.where((chat) => chat['id'] != id).toList();
      });
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ApiErrorMessage.clean(
              error,
              fallback: tr('মুছতে ব্যর্থ', 'Could not delete'),
            ),
          ),
        ),
      );
    }
  }

  String _date(Object? value) {
    final time = DateTime.tryParse(value?.toString() ?? '')?.toLocal();
    if (time == null) return '';
    String two(int number) => number.toString().padLeft(2, '0');
    return '${two(time.day)}/${two(time.month)}/${time.year} · '
        '${two(time.hour)}:${two(time.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: const HealthBridgeBackButton(),
        title: Text(tr('আগের চ্যাট', 'Chat history')),
        actions: [
          if (_chats.isNotEmpty)
            IconButton(
              tooltip: tr('সব মুছুন', 'Delete all'),
              onPressed: _delete,
              icon: const Icon(Icons.delete_sweep_outlined),
            ),
        ],
      ),
      body: ResponsivePageContainer(
        child: ListStateView(
          loading: _loading,
          error: _error,
          isEmpty: _chats.isEmpty,
          onRetry: _load,
          emptyMessage: tr('কোনো চ্যাট নেই', 'No saved chats'),
          child: ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: _chats.length,
            itemBuilder: (context, index) {
              final chat = _chats[index];
              final id = chat['id'].toString();
              final emergency = chat['highest_triage'] == 'emergency';
              return Card(
                child: ListTile(
                  leading: Icon(
                    emergency
                        ? Icons.warning_amber_rounded
                        : Icons.chat_bubble_outline_rounded,
                    color: emergency
                        ? AppColors.emergencyCoral
                        : AppColors.primaryTeal,
                  ),
                  title: Text(
                    chat['title']?.toString() ?? '',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(_date(chat['last_message_at'])),
                  trailing: IconButton(
                    tooltip: tr('মুছুন', 'Delete'),
                    onPressed: () => _delete(id: id),
                    icon: const Icon(Icons.delete_outline_rounded),
                  ),
                  onTap: () => Navigator.pop(context, id),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

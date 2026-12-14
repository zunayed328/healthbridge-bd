import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/services/health_chat_service.dart';
import '../../shared/theme/app_colors.dart';

class HealthAssistantScreen extends StatefulWidget {
  final HealthChatService? service;

  const HealthAssistantScreen({super.key, this.service});

  @override
  State<HealthAssistantScreen> createState() => _HealthAssistantScreenState();
}

class _HealthAssistantScreenState extends State<HealthAssistantScreen> {
  static const _prompts = [
    'জ্বর ও গায়ে ব্যথা হলে কী করব?',
    'Napa Extra ও Ace Plus কি একই?',
    'What should I ask a doctor about medicine side effects?',
  ];

  late final _service = widget.service ?? HealthChatService();
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  final List<_ChatEntry> _entries = [];
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _send([String? suggestion]) async {
    final message = (suggestion ?? _controller.text).trim();
    if (message.length < 2 || _sending) return;
    setState(() {
      _error = null;
      _sending = true;
      _entries.add(_ChatEntry(message: message, isUser: true));
      _controller.clear();
    });
    try {
      final response = await _service.sendMessage(message);
      if (!mounted) return;
      setState(() {
        _entries.add(
          _ChatEntry(
            message: response['answer']?.toString() ?? '',
            isUser: false,
            emergency: response['emergency'] == true,
            medicines: (response['matched_medicines'] as List<dynamic>? ?? [])
                .whereType<Map>()
                .map((item) => Map<String, dynamic>.from(item))
                .toList(),
            doctors: (response['matched_doctors'] as List<dynamic>? ?? [])
                .whereType<Map>()
                .map((item) => Map<String, dynamic>.from(item))
                .toList(),
            disclaimer: response['disclaimer']?.toString() ?? '',
          ),
        );
      });
      _scrollToEnd();
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = 'Could not send message: $error');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('AI স্বাস্থ্য সহকারী / AI Health Assistant'),
        ),
        body: Column(
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(12, 8, 12, 4),
              child: Card(
                color: AppColors.warningLight,
                child: Padding(
                  padding: EdgeInsets.all(12),
                  child: Text(
                    'এটি ডাক্তারের বিকল্প নয়। Do not use for diagnosis or '
                    'prescriptions. Messages may be sent to Gemini if enabled '
                    'by the service configuration.',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ),
            if (_entries.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: _prompts
                      .map(
                        (prompt) => ActionChip(
                          label: Text(prompt),
                          onPressed: _sending ? null : () => _send(prompt),
                        ),
                      )
                      .toList(),
                ),
              ),
            Expanded(
              child: ListView.builder(
                controller: _scrollController,
                padding: const EdgeInsets.all(12),
                itemCount: _entries.length,
                itemBuilder: (context, index) {
                  final entry = _entries[index];
                  return Align(
                    alignment: entry.isUser
                        ? Alignment.centerRight
                        : Alignment.centerLeft,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 360),
                      child: Card(
                        color: entry.isUser
                            ? AppColors.primaryLight
                            : Colors.white,
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(entry.message),
                              if (!entry.isUser) ...[
                                if (entry.emergency) ...[
                                  const SizedBox(height: 8),
                                  FilledButton.icon(
                                    onPressed: () async {
                                      await launchUrl(
                                        Uri(scheme: 'tel', path: '999'),
                                      );
                                    },
                                    icon: const Icon(Icons.call),
                                    label: const Text('Call 999'),
                                  ),
                                ],
                                for (final medicine in entry.medicines)
                                  ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    title: Text(
                                      medicine['brand_name']?.toString() ?? '',
                                    ),
                                    subtitle: Text(
                                      '${medicine['generic_name'] ?? ''}'
                                      ' · ${medicine['data_label'] ?? 'Catalog data'}',
                                    ),
                                  ),
                                for (final doctor in entry.doctors)
                                  ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    leading: const Icon(Icons.person_outline),
                                    title: Text(
                                      doctor['specialty']?.toString() ?? '',
                                    ),
                                    subtitle: Text(
                                      '${doctor['name'] ?? ''} · '
                                      '${doctor['data_label'] ?? 'Sample data'}',
                                    ),
                                  ),
                                if (entry.disclaimer.isNotEmpty)
                                  Text(
                                    entry.disclaimer,
                                    style: const TextStyle(
                                      color: AppColors.textSecondary,
                                      fontSize: 12,
                                    ),
                                  ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(_error!, style: const TextStyle(color: Colors.red)),
              ),
            if (_sending) const LinearProgressIndicator(),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _controller,
                        minLines: 1,
                        maxLines: 4,
                        onSubmitted: (_) => _send(),
                        decoration: const InputDecoration(
                          hintText: 'আপনার প্রশ্ন লিখুন / Ask a question',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      onPressed: _sending ? null : () => _send(),
                      icon: const Icon(Icons.send),
                      tooltip: 'Send',
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
}

class _ChatEntry {
  final String message;
  final bool isUser;
  final bool emergency;
  final List<Map<String, dynamic>> medicines;
  final List<Map<String, dynamic>> doctors;
  final String disclaimer;

  const _ChatEntry({
    required this.message,
    required this.isUser,
    this.emergency = false,
    this.medicines = const [],
    this.doctors = const [],
    this.disclaimer = '',
  });
}

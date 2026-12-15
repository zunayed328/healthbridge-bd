import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/services/health_chat_service.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/widgets/glass_components.dart';
import '../../shared/widgets/responsive_layout.dart';

class HealthAssistantScreen extends StatefulWidget {
  final HealthChatService? service;

  const HealthAssistantScreen({super.key, this.service});

  @override
  State<HealthAssistantScreen> createState() => _HealthAssistantScreenState();
}

class _HealthAssistantScreenState extends State<HealthAssistantScreen> {
  static const _prompts = [
    'জ্বর ও গায়ে ব্যথা হলে কী করব?',
    'অ্যাসিডিটি বা বুক জ্বালাপোড়া হলে কী করব?',
    'পানিশূন্যতা ও দুর্বলতায় প্রাথমিক করণীয় কী?',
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
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        leading: const HealthBridgeBackButton(),
        title: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: AppColors.primaryTealLight,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.auto_awesome_rounded,
                size: 18,
                color: AppColors.primaryTeal,
              ),
            ),
            const SizedBox(width: 10),
            const Flexible(
              child: Text(
                'AI স্বাস্থ্য সহকারী / AI Health Assistant',
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
      body: ResponsivePageContainer(
        child: Column(
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(12, 8, 12, 6),
              child: GlassNotificationBanner.warning(
                icon: Icons.health_and_safety_outlined,
                title: 'চিকিৎসা সতর্কতা · Medical Notice',
                message: 'এটি ডাক্তারের বিকল্প নয়। Do not use for diagnosis or '
                    'prescriptions. Messages may be sent to Gemini if enabled '
                    'by the service configuration.',
                padding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              ),
            ),
            if (_entries.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(left: 2, bottom: 6),
                      child: Text(
                        'দ্রুত প্রশ্ন · Quick Prompts',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: isDark ? Colors.white70 : AppColors.slateMuted,
                        ),
                      ),
                    ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: _prompts
                          .map(
                            (prompt) => ActionChip(
                              avatar: const Icon(
                                Icons.chat_bubble_outline_rounded,
                                size: 15,
                                color: AppColors.primaryTeal,
                              ),
                              backgroundColor: isDark
                                  ? AppColors.darkSurfaceElevated
                                  : Colors.white.withValues(alpha: 0.85),
                              side: BorderSide(
                                color: AppColors.primaryTeal
                                    .withValues(alpha: 0.22),
                              ),
                              label: Text(
                                prompt,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: isDark
                                      ? Colors.white
                                      : AppColors.slateInk,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              onPressed: _sending ? null : () => _send(prompt),
                            ),
                          )
                          .toList(),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: ListView.builder(
                controller: _scrollController,
                padding: const EdgeInsets.all(12),
                itemCount: _entries.length,
                itemBuilder: (context, index) {
                  final entry = _entries[index];
                  return _buildChatBubble(context, entry);
                },
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
                child: GlassNotificationBanner.emergency(
                  message: _error!,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                ),
              ),
            if (_sending)
              const LinearProgressIndicator(
                color: AppColors.primaryTeal,
                backgroundColor: AppColors.primaryTealLight,
              ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                child: GlassCard(
                  padding: const EdgeInsets.fromLTRB(12, 6, 8, 6),
                  borderRadius: 24,
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _controller,
                          minLines: 1,
                          maxLines: 4,
                          onSubmitted: (_) => _send(),
                          decoration: const InputDecoration(
                            filled: false,
                            hintText: 'আপনার প্রশ্ন লিখুন / Ask a question',
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 10,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        onPressed: _sending ? null : () => _send(),
                        style: IconButton.styleFrom(
                          backgroundColor: AppColors.primaryTeal,
                          foregroundColor: Colors.white,
                        ),
                        icon: const Icon(Icons.send_rounded),
                        tooltip: 'Send',
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChatBubble(BuildContext context, _ChatEntry entry) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    if (entry.isUser) {
      return Align(
        alignment: Alignment.centerRight,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Container(
            margin: const EdgeInsets.symmetric(vertical: 5),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppColors.primaryTeal, AppColors.primaryTealDark],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(18),
                topRight: Radius.circular(18),
                bottomLeft: Radius.circular(18),
                bottomRight: Radius.circular(6),
              ),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primaryTeal.withValues(alpha: 0.22),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Text(
              entry.message,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: Colors.white,
              ),
            ),
          ),
        ),
      );
    }

    return Align(
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 5),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isDark
                ? AppColors.darkSurface.withValues(alpha: 0.92)
                : Colors.white.withValues(alpha: 0.92),
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(18),
              topRight: Radius.circular(18),
              bottomRight: Radius.circular(18),
              bottomLeft: Radius.circular(6),
            ),
            border: Border.all(
              color: entry.emergency
                  ? AppColors.emergencyCoral.withValues(alpha: 0.45)
                  : (isDark ? AppColors.glassBorderDark : AppColors.border),
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.slateInk.withValues(alpha: isDark ? 0.2 : 0.05),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (entry.emergency) ...[
                const StatusPillBadge.emergency(
                  label: 'Urgent Triage · জরুরি সতর্কতা',
                  compact: true,
                ),
                const SizedBox(height: 8),
              ],
              Text(entry.message, style: theme.textTheme.bodyMedium),
              if (entry.emergency) ...[
                const SizedBox(height: 10),
                FilledButton.icon(
                  onPressed: () async {
                    await launchUrl(
                      Uri(scheme: 'tel', path: '999'),
                    );
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.emergencyCoral,
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.call_rounded),
                  label: const Text('Call 999'),
                ),
              ],
              for (final medicine in entry.medicines)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(
                    Icons.medication_outlined,
                    color: AppColors.primaryTeal,
                  ),
                  title: Text(
                    medicine['brand_name']?.toString() ?? '',
                    style: theme.textTheme.titleSmall,
                  ),
                  subtitle: Text(
                    '${medicine['generic_name'] ?? ''}'
                    ' · ${medicine['data_label'] ?? 'Catalog data'}',
                  ),
                ),
              for (final doctor in entry.doctors)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(
                    Icons.person_outline_rounded,
                    color: AppColors.primaryTeal,
                  ),
                  title: Text(
                    doctor['specialty']?.toString() ?? '',
                    style: theme.textTheme.titleSmall,
                  ),
                  subtitle: Text(
                    '${doctor['name'] ?? ''} · '
                    '${doctor['data_label'] ?? 'Sample data'}',
                  ),
                ),
              if (entry.disclaimer.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  entry.disclaimer,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: isDark ? Colors.white60 : AppColors.textSecondary,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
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

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/services/health_chat_service.dart';
import '../../core/utils/api_error_message.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/widgets/desktop_shell.dart';
import '../../shared/widgets/glass_components.dart';
import '../../shared/widgets/responsive_layout.dart';
import 'chat_bubbles.dart';
import 'chat_entry.dart';
import 'chat_history_screen.dart';
import '../../shared/localization/tr.dart' hide hasBengali;

class HealthAssistantScreen extends StatefulWidget {
  final HealthChatService? service;

  const HealthAssistantScreen({super.key, this.service});

  @override
  State<HealthAssistantScreen> createState() => _HealthAssistantScreenState();
}

class _HealthAssistantScreenState extends State<HealthAssistantScreen> {
  static List<String> get _prompts => [
        tr('জ্বর ও গায়ে ব্যথা হলে কী করব?',
            'What should I do for fever and body ache?'),
        tr('অ্যাসিডিটি বা বুক জ্বালাপোড়া হলে কী করব?',
            'What should I do for acidity or heartburn?'),
        tr('পানিশূন্যতা ও দুর্বলতায় প্রাথমিক করণীয় কী?',
            'What are the first steps for dehydration and weakness?'),
        tr('Napa Extra ও Ace Plus কি একই?',
            'Are Napa Extra and Ace Plus the same?'),
        tr('ওষুধের পার্শ্বপ্রতিক্রিয়া নিয়ে ডাক্তারকে কী জিজ্ঞাসা করব?',
            'What should I ask a doctor about medicine side effects?'),
      ];

  late final _service = widget.service ?? HealthChatService();
  late final bool _savesChats = _service.canSaveChats;
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  final List<ChatEntry> _entries = [];
  String? _sessionId;
  bool _sending = false;
  bool _loadingChat = false;
  String? _error;

  /// Null until the user has chosen. AI is not used before that.
  bool? _aiConsent;
  bool _consentLoaded = false;

  /// Changes with every new or opened chat, so late replies are ignored.
  int _conversation = 0;

  @override
  void initState() {
    super.initState();
    if (_savesChats) _loadConsent();
  }

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadConsent() async {
    final preferences = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _aiConsent = preferences.getBool(HealthChatService.consentKey);
      _consentLoaded = true;
    });
  }

  Future<void> _setConsent(bool value) async {
    setState(() => _aiConsent = value);
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool(HealthChatService.consentKey, value);
  }

  Future<void> _send([String? suggestion]) async {
    final message = (suggestion ?? _controller.text).trim();
    if (message.isEmpty || _sending || _loadingChat) return;
    if (suggestion == null) _controller.clear();
    final entry = ChatEntry.user(message);
    setState(() => _entries.add(entry));
    await _deliver(entry);
  }

  Future<void> _retry(ChatEntry failed) async {
    if (_sending) return;
    final entry = failed.asFailed(failed: false);
    setState(() => _entries[_entries.indexOf(failed)] = entry);
    await _deliver(entry);
  }

  Future<void> _deliver(ChatEntry entry) async {
    final conversation = _conversation;
    setState(() {
      _error = null;
      _sending = true;
    });
    _scrollToEnd();
    try {
      final ChatEntry reply;
      String? sessionId;
      if (_savesChats) {
        final response = await _service.sendChatMessage(
          message: entry.message,
          clientMessageId: entry.clientId,
          aiConsent: _aiConsent ?? false,
          sessionId: _sessionId,
        );
        sessionId = (response['session'] as Map)['id'].toString();
        reply = ChatEntry.reply(
          Map<String, dynamic>.from(response['reply'] as Map),
        );
      } else {
        final response = await _service.sendMessage(entry.message);
        reply = ChatEntry.reply(
          response,
          disclaimer: response['disclaimer']?.toString() ?? '',
        );
      }
      if (!mounted || conversation != _conversation) return;
      setState(() {
        _sessionId = sessionId;
        _sending = false;
        _entries.add(reply);
      });
      _scrollToEnd();
    } catch (error) {
      if (!mounted || conversation != _conversation) return;
      setState(() {
        _sending = false;
        // The chat was deleted, so trying again starts a new one.
        if (error is DioException && error.response?.statusCode == 404) {
          _sessionId = null;
        }
        final index = _entries.indexOf(entry);
        if (index >= 0) _entries[index] = entry.asFailed(failed: true);
        _error = ApiErrorMessage.clean(
          error,
          fallback: tr('উত্তর আনা যায়নি। জরুরি হলে ৯৯৯-এ কল করুন',
              'Could not get an answer. In an emergency call 999.'),
        );
      });
    }
  }

  void _newChat() {
    setState(() {
      _conversation++;
      _entries.clear();
      _sessionId = null;
      _sending = false;
      _loadingChat = false;
      _error = null;
    });
  }

  Future<void> _openHistory() async {
    final id = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => ChatHistoryScreen(
          service: _service,
          onDeleted: (deleted) {
            if (mounted && (deleted == null || deleted == _sessionId)) {
              _newChat();
            }
          },
        ),
      ),
    );
    if (id == null || !mounted) return;
    _newChat();
    final conversation = _conversation;
    setState(() => _loadingChat = true);
    try {
      final chat = await _service.getChat(id);
      if (!mounted || conversation != _conversation) return;
      setState(() {
        _sessionId = id;
        _loadingChat = false;
        for (final item in (chat['messages'] as List<dynamic>? ?? [])) {
          final json = Map<String, dynamic>.from(item as Map);
          _entries.add(
            json['role'] == 'user'
                ? ChatEntry.user(json['text']?.toString() ?? '')
                : ChatEntry.reply(json),
          );
        }
      });
      _scrollToEnd();
    } catch (error) {
      if (!mounted || conversation != _conversation) return;
      setState(() {
        _loadingChat = false;
        _error = ApiErrorMessage.clean(
          error,
          fallback: tr('চ্যাটটি খোলা যায়নি', 'Could not open the chat'),
        );
      });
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

  Widget _chip(String text, {IconData? icon}) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return ActionChip(
      avatar: icon == null
          ? null
          : Icon(icon, size: 15, color: AppColors.accentOn(context)),
      backgroundColor: isDark
          ? AppColors.darkSurfaceElevated
          : Colors.white.withValues(alpha: 0.85),
      side: BorderSide(color: AppColors.primaryTeal.withValues(alpha: 0.22)),
      label: Text(
        text,
        style: theme.textTheme.bodySmall?.copyWith(
          color: isDark ? Colors.white : AppColors.slateInk,
          fontWeight: FontWeight.w500,
        ),
      ),
      onPressed: _sending ? null : () => _send(text),
    );
  }

  Widget _buildConsent() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
      child: GlassCard(
        padding: const EdgeInsets.all(14),
        borderRadius: 18,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              tr('AI দিয়ে উত্তর চান?', 'Use AI answers?'),
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 6),
            Text(
              tr('রাজি হলে আপনার বার্তা ও এই চ্যাটের আগের কথা Google Gemini-তে যাবে। অ্যাকাউন্টের নাম পাঠানো হয় না, লেখা ফোন নম্বর ও ইমেইল মুছে দেওয়া হয়। না চাইলে নির্ধারিত নিরাপত্তা নিয়মের উত্তর পাবেন।',
                  'If you agree, your messages in this chat go to Google Gemini, without your account name and with phone numbers and emails removed. Otherwise you get fixed safety text.'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                FilledButton(
                  onPressed: () => _setConsent(true),
                  child: Text(tr('রাজি', 'Agree')),
                ),
                OutlinedButton(
                  onPressed: () => _setConsent(false),
                  child: Text(tr('AI ছাড়া', 'Without AI')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final last = _entries.isEmpty ? null : _entries.last;
    final quickReplies =
        last == null || last.isUser ? const <String>[] : last.quickReplies;
    // Everything above the messages scrolls away with them.
    final header = <Widget>[
      if (_savesChats && _consentLoaded && _aiConsent == null) _buildConsent(),
      if (_entries.isEmpty && !_loadingChat)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 2, bottom: 6),
                child: Text(
                  tr('দ্রুত প্রশ্ন', 'Quick Prompts'),
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: isDark ? Colors.white70 : AppColors.slateMuted,
                  ),
                ),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final prompt in _prompts)
                    _chip(prompt, icon: Icons.chat_bubble_outline_rounded),
                ],
              ),
            ],
          ),
        ),
    ];

    return Scaffold(
      appBar: AppBar(
        leading: const HealthBridgeBackButton(),
        titleSpacing: 0,
        title: Text(
          tr('AI স্বাস্থ্য সহকারী', 'AI Health Assistant'),
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          TextButton.icon(
            onPressed: call999,
            style: TextButton.styleFrom(
              foregroundColor: AppColors.emergencyCoral,
              visualDensity: VisualDensity.compact,
            ),
            icon: const Icon(Icons.call_rounded, size: 18),
            label: const Text('999'),
          ),
          if (_savesChats)
            PopupMenuButton<String>(
              tooltip: tr('মেনু', 'Menu'),
              onSelected: (choice) {
                switch (choice) {
                  case 'new':
                    _newChat();
                  case 'history':
                    _openHistory();
                  case 'ai':
                    _setConsent(!(_aiConsent ?? false));
                }
              },
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: 'new',
                  child: Text(tr('নতুন চ্যাট', 'New chat')),
                ),
                PopupMenuItem(
                  value: 'history',
                  child: Text(tr('আগের চ্যাট', 'Chat history')),
                ),
                CheckedPopupMenuItem(
                  value: 'ai',
                  checked: _aiConsent ?? false,
                  child: Text(tr('AI উত্তর', 'AI answers')),
                ),
              ],
            ),
        ],
      ),
      body: ResponsivePageContainer(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
              child: GlassNotificationBanner.warning(
                icon: Icons.health_and_safety_outlined,
                title: tr('চিকিৎসা সতর্কতা', 'Medical Notice'),
                message: tr(
                    'এটি ডাক্তারের বিকল্প নয়। রোগ নির্ণয় বা প্রেসক্রিপশনের জন্য ব্যবহার করবেন না।${_savesChats ? '' : ' বার্তা Google Gemini-তে যেতে পারে।'}',
                    'Not a substitute for a doctor. Do not use for diagnosis or prescriptions.${_savesChats ? '' : ' Messages may be sent to Google Gemini.'}'),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              ),
            ),
            Expanded(
              child: _loadingChat
                  ? const Center(child: CircularProgressIndicator())
                  : ListView(
                      controller: _scrollController,
                      padding: const EdgeInsets.all(12),
                      children: [
                        ...header,
                        for (final entry in _entries)
                          entry.isUser
                              ? UserBubble(
                                  entry: entry,
                                  onRetry:
                                      _sending ? null : () => _retry(entry),
                                )
                              : AssistantBubble(entry: entry),
                        if (_sending) const TypingBubble(),
                        if (quickReplies.isNotEmpty && !_sending)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                for (final reply in quickReplies) _chip(reply),
                              ],
                            ),
                          ),
                      ],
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
                        // On a computer Enter sends; Shift+Enter adds a line.
                        child: CallbackShortcuts(
                          bindings: {
                            if (isDesktopWidth(context))
                              const SingleActivator(LogicalKeyboardKey.enter):
                                  () {
                                if (!_sending) _send();
                              },
                          },
                          child: TextField(
                            controller: _controller,
                            minLines: 1,
                            maxLines: 4,
                            maxLength: 2000,
                            buildCounter: (
                              _, {
                              required currentLength,
                              required isFocused,
                              required maxLength,
                            }) =>
                                null,
                            onSubmitted: (_) => _send(),
                            decoration: InputDecoration(
                              filled: false,
                              hintText:
                                  tr('আপনার প্রশ্ন লিখুন', 'Ask a question'),
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 10,
                              ),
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
                        tooltip: tr('পাঠান', 'Send'),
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
}

import 'package:flutter/material.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/demo_service.dart';
import '../../shared/theme/app_colors.dart';
import '../payments/payment_history_screen.dart';
import 'edit_profile_screen.dart';

class SettingsScreen extends StatefulWidget {
  final DemoService? demoService;
  final AuthService? authService;

  const SettingsScreen({
    super.key,
    this.demoService,
    this.authService,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final DemoService _demo = widget.demoService ?? DemoService();
  late final AuthService _auth = widget.authService ?? AuthService();
  bool _loading = true;
  bool _notifications = true;
  String _language = 'bn';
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
      final settings = await _demo.getSettings();
      if (!mounted) return;
      setState(() {
        _language = settings['language']?.toString() ?? 'bn';
        _notifications = settings['notifications_enabled'] as bool? ?? true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'সেটিংস লোড করা যায়নি');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _saveSettings() async {
    try {
      await _demo.updateSettings(
        language: _language,
        notificationsEnabled: _notifications,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('সেটিংস সংরক্ষিত · Settings saved')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('সেটিংস সংরক্ষণ করা যায়নি')),
      );
    }
  }

  Future<void> _chooseLanguage() async {
    final selected = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(
              title: Text('ভাষা নির্বাচন / Choose language',
                  style: TextStyle(fontWeight: FontWeight.bold)),
            ),
            for (final option in [
              ('bn', 'বাংলা', 'Bengali'),
              ('en', 'English', 'English'),
            ])
              ListTile(
                leading: Icon(
                  _language == option.$1
                      ? Icons.radio_button_checked
                      : Icons.radio_button_off,
                  color: AppColors.primary,
                ),
                title: Text('${option.$2} / ${option.$3}'),
                onTap: () => Navigator.pop(context, option.$1),
              ),
          ],
        ),
      ),
    );
    if (selected == null || !mounted) return;
    setState(() => _language = selected);
    await _saveSettings();
  }

  Future<void> _changePassword() async {
    final current = TextEditingController();
    final next = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('পাসওয়ার্ড পরিবর্তন'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: current,
              obscureText: true,
              decoration:
                  const InputDecoration(labelText: 'বর্তমান পাসওয়ার্ড'),
            ),
            TextField(
              controller: next,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'নতুন পাসওয়ার্ড'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('বাতিল'),
          ),
          ElevatedButton(
            onPressed: () async {
              try {
                await _auth.changePassword(current.text, next.text);
                if (!dialogContext.mounted) return;
                Navigator.pop(dialogContext);
                ScaffoldMessenger.of(dialogContext).showSnackBar(
                  const SnackBar(content: Text('পাসওয়ার্ড পরিবর্তিত হয়েছে')),
                );
              } catch (_) {
                if (!dialogContext.mounted) return;
                ScaffoldMessenger.of(dialogContext).showSnackBar(
                  const SnackBar(
                      content: Text('পাসওয়ার্ড পরিবর্তন করা যায়নি')),
                );
              }
            },
            child: const Text('সংরক্ষণ'),
          ),
        ],
      ),
    );
    current.dispose();
    next.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_error != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('প্রোফাইল ও সেটিংস')),
        body: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(_error!),
            TextButton(onPressed: _load, child: const Text('আবার চেষ্টা করুন')),
          ]),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('প্রোফাইল ও সেটিংস')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Chip(
            avatar: Icon(Icons.science_outlined, size: 18),
            label: Text('নমুনা ডেটা · Sample data'),
          ),
          Card(
            child: ListTile(
              leading: const CircleAvatar(
                backgroundColor: AppColors.primaryLight,
                child: Icon(Icons.person_outline, color: AppColors.primary),
              ),
              title: const Text('প্রোফাইল সম্পাদনা / Edit profile'),
              subtitle: const Text('আপনার প্রোফাইল তথ্য দেখুন ও সম্পাদনা করুন'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => EditProfileScreen(service: _demo),
                ),
              ),
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.receipt_long, color: AppColors.primary),
              title: const Text('পেমেন্ট ইতিহাস / Payment history'),
              subtitle: const Text('DEMO · কোনো বাস্তব লেনদেন নয়'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => PaymentHistoryScreen(service: _demo),
                ),
              ),
            ),
          ),
          Card(
            child: ListTile(
              leading:
                  const Icon(Icons.language_outlined, color: AppColors.primary),
              title: const Text('ভাষা / Language'),
              subtitle: Text(_language == 'bn' ? 'বাংলা' : 'English'),
              trailing: const Icon(Icons.chevron_right),
              onTap: _chooseLanguage,
            ),
          ),
          SwitchListTile(
            title: const Text('নোটিফিকেশন / Notifications'),
            value: _notifications,
            onChanged: (value) => setState(() => _notifications = value),
          ),
          ElevatedButton(
            onPressed: _saveSettings,
            child: const Text('সেটিংস সংরক্ষণ করুন / Save settings'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: _changePassword,
            child: const Text('পাসওয়ার্ড পরিবর্তন'),
          ),
        ],
      ),
    );
  }
}

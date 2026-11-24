import 'package:flutter/material.dart';
import '../../core/services/demo_service.dart';
import '../../core/services/auth_service.dart';
import '../../shared/theme/app_colors.dart';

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
  late final _demo = widget.demoService ?? DemoService();
  late final _auth = widget.authService ?? AuthService();
  final Map<String, TextEditingController> _controllers = {};
  bool _loading = true;
  bool _notifications = true;
  String _language = 'bn';
  String? _error;

  @override
  void initState() {
    super.initState();
    for (final key in [
      'name',
      'dob',
      'gender',
      'blood_group',
      'allergies',
      'chronic_conditions',
      'emergency_contact'
    ]) {
      _controllers[key] = TextEditingController();
    }
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final profile = await _demo.getProfile();
      final settings = await _demo.getSettings();
      if (!mounted) return;
      for (final entry in profile.entries) {
        if (_controllers.containsKey(entry.key)) {
          _controllers[entry.key]!.text = entry.value?.toString() ?? '';
        }
      }
      setState(() {
        _language = settings['language']?.toString() ?? 'bn';
        _notifications = settings['notifications_enabled'] as bool? ?? true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'প্রোফাইল লোড করা যায়নি');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _saveProfile() async {
    try {
      await _demo.updateProfile({
        for (final entry in _controllers.entries) entry.key: entry.value.text,
      });
      await _demo.updateSettings(
          language: _language, notificationsEnabled: _notifications);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('সংরক্ষণ হয়েছে · Saved')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('সংরক্ষণ করা যায়নি')),
      );
    }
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
                    const InputDecoration(labelText: 'বর্তমান পাসওয়ার্ড')),
            TextField(
                controller: next,
                obscureText: true,
                decoration:
                    const InputDecoration(labelText: 'নতুন পাসওয়ার্ড')),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('বাতিল')),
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
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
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
          const Text('নমুনা ডেটা · Sample data',
              style: TextStyle(color: AppColors.textSecondary)),
          const SizedBox(height: 12),
          ..._controllers.entries.map((entry) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: TextField(
                  controller: entry.value,
                  decoration: InputDecoration(
                    labelText: {
                          'name': 'নাম / Name',
                          'dob': 'জন্মতারিখ / DOB',
                          'gender': 'লিঙ্গ / Gender',
                          'blood_group': 'রক্তের গ্রুপ',
                          'allergies': 'অ্যালার্জি',
                          'chronic_conditions': 'দীর্ঘমেয়াদি অবস্থা',
                          'emergency_contact': 'জরুরি যোগাযোগ',
                        }[entry.key] ??
                        entry.key,
                  ),
                ),
              )),
          const SizedBox(height: 8),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'bn', label: Text('বাংলা')),
              ButtonSegment(value: 'en', label: Text('English')),
            ],
            selected: {_language},
            onSelectionChanged: (values) =>
                setState(() => _language = values.first),
          ),
          SwitchListTile(
            title: const Text('নোটিফিকেশন / Notifications'),
            value: _notifications,
            onChanged: (value) => setState(() => _notifications = value),
          ),
          ElevatedButton(
              onPressed: _saveProfile, child: const Text('সংরক্ষণ করুন')),
          const SizedBox(height: 8),
          OutlinedButton(
              onPressed: _changePassword,
              child: const Text('পাসওয়ার্ড পরিবর্তন')),
        ],
      ),
    );
  }
}

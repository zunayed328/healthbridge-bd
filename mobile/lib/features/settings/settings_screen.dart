import 'package:flutter/material.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/demo_service.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/theme/app_theme_controller.dart';
import '../../shared/localization/app_locale_controller.dart';
import '../../shared/localization/app_strings.dart';
import '../payments/payment_history_screen.dart';
import '../appointments/appointments_screen.dart';
import '../notifications/notifications_screen.dart';
import '../orders/orders_screen.dart';
import '../sos/blood_request_screen.dart';
import '../sos/sos_screen.dart';
import '../pharmacy/pharmacy_profile_screen.dart';
import 'edit_profile_screen.dart';

class SettingsScreen extends StatefulWidget {
  final DemoService? demoService;
  final AuthService? authService;
  final String role;

  const SettingsScreen({
    super.key,
    this.demoService,
    this.authService,
    this.role = 'patient',
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final DemoService _demo = widget.demoService ?? DemoService();
  late final AuthService _auth = widget.authService ?? AuthService();
  final _locale = appLocaleController;
  bool _loading = true;
  bool _notifications = true;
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
      await _locale.applyServerLanguage(
        settings['language']?.toString() ?? 'bn',
      );
      if (!mounted) return;
      setState(() {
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
        language: _locale.languageCode,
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

  Future<void> _setDarkMode(bool enabled) async {
    try {
      await appThemeController.setDarkMode(enabled);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('থিম সেটিং সংরক্ষণ করা যায়নি')),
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
            ListTile(
              title: Text(
                AppStrings.text(context, 'settings.language'),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            for (final option in [
              ('bn', 'বাংলা'),
              ('en', 'English'),
            ])
              ListTile(
                leading: Icon(
                  _locale.languageCode == option.$1
                      ? Icons.radio_button_checked
                      : Icons.radio_button_off,
                  color: AppColors.primary,
                ),
                title: Text(option.$2),
                onTap: () => Navigator.pop(context, option.$1),
              ),
          ],
        ),
      ),
    );
    if (selected == null || !mounted) return;
    try {
      await _locale.setLanguage(selected, service: _demo);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _locale.languageCode == 'en'
                ? 'Language saved locally; server update failed.'
                : 'ভাষা এই ডিভাইসে সংরক্ষিত; সার্ভার আপডেট হয়নি',
          ),
        ),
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
        appBar: AppBar(
          title: Text(AppStrings.text(context, 'settings.title')),
        ),
        body: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(_error!),
            TextButton(onPressed: _load, child: const Text('আবার চেষ্টা করুন')),
          ]),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(AppStrings.text(context, 'settings.title'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Chip(
            avatar: Icon(Icons.science_outlined, size: 18),
            label: Text('নমুনা ডেটা · Sample data'),
          ),
          if (widget.role == 'pharmacy')
            Card(
              child: ListTile(
                leading: const Icon(Icons.local_pharmacy_outlined,
                    color: AppColors.primary),
                title: const Text('ফার্মেসি প্রোফাইল / Pharmacy profile'),
                subtitle: const Text('ঠিকানা, সময় ও অবস্থান সম্পাদনা করুন'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const PharmacyProfileScreen(),
                  ),
                ),
              ),
            ),
          if (widget.role != 'pharmacy')
            Card(
              child: ListTile(
                leading: const CircleAvatar(
                  backgroundColor: AppColors.primaryLight,
                  child: Icon(Icons.person_outline, color: AppColors.primary),
                ),
                title: Text(AppStrings.text(context, 'settings.edit_profile')),
                subtitle:
                    const Text('আপনার প্রোফাইল তথ্য দেখুন ও সম্পাদনা করুন'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => EditProfileScreen(service: _demo),
                  ),
                ),
              ),
            ),
          if (widget.role != 'pharmacy')
            Card(
              child: ListTile(
                leading:
                    const Icon(Icons.receipt_long, color: AppColors.primary),
                title:
                    Text(AppStrings.text(context, 'settings.payment_history')),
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
              title: Text(AppStrings.text(context, 'settings.language')),
              subtitle:
                  Text(_locale.languageCode == 'bn' ? 'বাংলা' : 'English'),
              trailing: const Icon(Icons.chevron_right),
              onTap: _chooseLanguage,
            ),
          ),
          SwitchListTile(
            title: Text(AppStrings.text(context, 'settings.notifications')),
            value: _notifications,
            onChanged: (value) => setState(() => _notifications = value),
          ),
          SwitchListTile(
            key: const ValueKey('settings.dark_mode'),
            title: const Text('গাঢ় থিম / Dark mode'),
            subtitle: const Text('এই ডিভাইসে সংরক্ষিত / Saved on this device'),
            value: appThemeController.isDarkMode,
            onChanged: _setDarkMode,
          ),
          ElevatedButton(
            onPressed: _saveSettings,
            child: Text(AppStrings.text(context, 'settings.save')),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: _changePassword,
            child: Text(
              _locale.languageCode == 'bn'
                  ? 'পাসওয়ার্ড পরিবর্তন'
                  : 'Change password',
            ),
          ),
          if (widget.role != 'pharmacy') ...[
            const Divider(height: 32),
            Text(
              AppStrings.text(context, 'more.title'),
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            _moreEntry(
              context,
              AppStrings.text(context, 'settings.orders'),
              Icons.shopping_bag_outlined,
              const OrdersScreen(),
            ),
            _moreEntry(
              context,
              AppStrings.text(context, 'appointments.title'),
              Icons.event_note_outlined,
              AppointmentsScreen(service: _demo),
            ),
            _moreEntry(
              context,
              AppStrings.text(context, 'settings.notifications_page'),
              Icons.notifications_none_outlined,
              const NotificationsScreen(),
            ),
            _moreEntry(
              context,
              AppStrings.text(context, 'settings.blood'),
              Icons.bloodtype_outlined,
              BloodRequestScreen(service: _demo),
            ),
            _moreEntry(
              context,
              AppStrings.text(context, 'settings.sos'),
              Icons.emergency_outlined,
              SosScreen(service: _demo),
            ),
          ],
        ],
      ),
    );
  }

  Widget _moreEntry(
    BuildContext context,
    String title,
    IconData icon,
    Widget screen,
  ) {
    return Card(
      child: ListTile(
        leading: Icon(icon, color: AppColors.primary),
        title: Text(title),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => screen),
        ),
      ),
    );
  }
}

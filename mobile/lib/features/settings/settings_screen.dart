import 'package:flutter/material.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/demo_service.dart';
import '../../core/utils/api_error_message.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/theme/app_theme_controller.dart';
import '../../shared/localization/app_locale_controller.dart';
import '../../shared/localization/app_strings.dart';
import '../../shared/widgets/glass_components.dart';
import '../../shared/widgets/responsive_layout.dart';
import '../payments/payment_history_screen.dart';
import '../auth/login_screen.dart';
import '../appointments/appointments_screen.dart';
import '../notifications/notifications_screen.dart';
import '../orders/orders_screen.dart';
import '../sos/blood_request_screen.dart';
import '../sos/sos_screen.dart';
import '../pharmacy/pharmacy_profile_screen.dart';
import 'edit_profile_screen.dart';
import 'legal_documents_screen.dart';
import 'password_reset_screen.dart';
import '../reminders/medicine_reminder_screen.dart';
import '../reminders/medicine_reminder_service.dart';
import '../activity/my_activity_screen.dart';
import '../../shared/localization/tr.dart';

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
  Map<String, dynamic> _profile = AuthService.profile.value ?? {};

  @override
  void initState() {
    super.initState();
    AuthService.profile.addListener(_onProfileChanged);
    _load();
    _loadProfile();
  }

  void _onProfileChanged() {
    if (mounted) setState(() => _profile = AuthService.profile.value ?? {});
  }

  @override
  void dispose() {
    AuthService.profile.removeListener(_onProfileChanged);
    super.dispose();
  }

  Future<void> _loadProfile() async {
    try {
      final profile = await _auth.getMe();
      if (mounted) setState(() => _profile = profile);
    } catch (_) {
      // Settings remain usable if profile details cannot be loaded.
    }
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
        _notifications = settings['notifications_enabled'] as bool? ?? true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = tr('সেটিংস লোড করা যায়নি', 'Could not load settings'));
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
        SnackBar(content: Text(tr('সেটিংস সংরক্ষিত', 'Settings saved'))),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('সেটিংস সংরক্ষণ করা যায়নি', 'Could not save settings'))),
      );
    }
  }

  Future<void> _setDarkMode(bool enabled) async {
    try {
      await appThemeController.setDarkMode(enabled);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('থিম সেটিং সংরক্ষণ করা যায়নি', 'Could not save the theme'))),
      );
    }
  }

  Future<void> _toggleLanguage() async {
    final selected = _locale.languageCode == 'bn' ? 'en' : 'bn';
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
    // Not disposed here: the dialog still uses them during its exit animation.
    final current = TextEditingController();
    final next = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr('পাসওয়ার্ড পরিবর্তন', 'Change password')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: current,
              obscureText: true,
              decoration:
                  InputDecoration(labelText: tr('বর্তমান পাসওয়ার্ড', 'Current password')),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: next,
              obscureText: true,
              decoration: InputDecoration(labelText: tr('নতুন পাসওয়ার্ড', 'New password')),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(tr('বাতিল', 'Cancel')),
          ),
          ElevatedButton(
            onPressed: () async {
              try {
                await _auth.changePassword(current.text, next.text);
                if (!dialogContext.mounted) return;
                Navigator.pop(dialogContext);
                ScaffoldMessenger.of(dialogContext).showSnackBar(
                  SnackBar(content: Text(tr('পাসওয়ার্ড পরিবর্তিত হয়েছে', 'Password changed'))),
                );
              } catch (error) {
                if (!dialogContext.mounted) return;
                ScaffoldMessenger.of(dialogContext).showSnackBar(
                  SnackBar(
                    content: Text(
                      ApiErrorMessage.clean(
                        error,
                        fallback: tr('পাসওয়ার্ড পরিবর্তন করা যায়নি', 'Could not change the password'),
                      ),
                    ),
                  ),
                );
              }
            },
            child: Text(tr('সংরক্ষণ', 'Save')),
          ),
        ],
      ),
    );
  }

  Future<void> _forgotPassword() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PasswordResetScreen(authService: _auth),
      ),
    );
  }

  Future<void> _logout() async {
    await _auth.logout();
    if (!mounted) return;
    Navigator.of(context, rootNavigator: true).pushNamedAndRemoveUntil(
      '/login',
      (_) => false,
    );
  }

  Future<void> _deleteAccount() async {
    final confirmation = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(tr('অ্যাকাউন্ট মুছুন', 'Delete account')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tr('এতে এই অ্যাকাউন্টের প্রবেশ বন্ধ হবে এবং প্রোফাইল, অর্ডার, স্বাস্থ্য রেকর্ড, AI চ্যাট, এই ফোনের রিমাইন্ডার ও আপনার প্রেসক্রিপশন মুছে যাবে। এটি আর ফেরানো যাবে না। চালিয়ে যেতে DELETE লিখুন।', 'This closes the account and deletes the profile, orders, health records, AI chats, reminders on this phone and your prescriptions. This cannot be undone. Type DELETE to continue.'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: confirmation,
                onChanged: (_) => setDialogState(() {}),
                decoration: const InputDecoration(labelText: 'DELETE'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(tr('বাতিল', 'Cancel')),
            ),
            TextButton(
              onPressed: confirmation.text.trim() == 'DELETE'
                  ? () => Navigator.pop(dialogContext, true)
                  : null,
              child: Text(tr('অ্যাকাউন্ট মুছুন', 'Delete')),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await _auth.deleteAccount();
      try {
        await MedicineReminderService.instance.clearAll();
      } catch (error) {
        debugPrint('Reminders could not be cleared: $error');
      }
      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
        MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
        (_) => false,
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('অ্যাকাউন্ট মুছতে ব্যর্থ হয়েছে', 'Could not delete the account'))),
      );
    }
  }

  String get _roleName => switch (widget.role) {
        'doctor' => tr('ডাক্তার', 'Doctor'),
        'pharmacy' || 'pharmacy_owner' => tr('ফার্মেসি', 'Pharmacy'),
        'admin' => tr('অ্যাডমিন', 'Admin'),
        _ => tr('রোগী', 'Patient'),
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_error != null) {
      return Scaffold(
        appBar: AppBar(
          leading: const HealthBridgeBackButton(),
          title: Text(AppStrings.text(context, 'settings.title')),
        ),
        body: Center(
          child: GlassCard(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_error!),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: _load,
                  child: Text(tr('আবার চেষ্টা করুন', 'Retry')),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final avatarUrl = AuthService.mediaUrl(_profile['avatar_url']?.toString());
    final fullName = _profile['full_name']?.toString().trim() ?? '';

    return Scaffold(
      appBar: AppBar(
        leading: const HealthBridgeBackButton(),
        title: Text(AppStrings.text(context, 'settings.title')),
      ),
      body: ResponsivePageContainer(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            LiquidWaveHeader(
              borderRadius: 22,
              padding: const EdgeInsets.all(14),
              child: GlassCard(
                padding: const EdgeInsets.all(12),
                borderRadius: 16,
                tintColor: Colors.white.withValues(alpha: 0.16),
                borderColor: Colors.white.withValues(alpha: 0.35),
                shadows: const [],
                child: Row(
                  children: [
                    GlassAvatar(
                      imageUrl: avatarUrl,
                      radius: 24,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            fullName.isNotEmpty
                                ? fullName
                                : (_locale.languageCode == 'bn'
                                    ? 'অ্যাকাউন্ট প্রোফাইল'
                                    : 'Account profile'),
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            _roleName,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: Colors.white.withValues(alpha: 0.85),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            _sectionCard(
              context,
              children: [
                if (widget.role == 'pharmacy' ||
                    widget.role == 'pharmacy_owner')
                  ListTile(
                    leading: Icon(
                      Icons.local_pharmacy_outlined,
                      color: AppColors.accentOn(context),
                    ),
                    title: Text(tr('ফার্মেসি প্রোফাইল', 'Pharmacy profile')),
                    subtitle: Text(tr('ঠিকানা, সময় ও অবস্থান সম্পাদনা করুন', 'Edit address, hours and location')),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const PharmacyProfileScreen(),
                      ),
                    ),
                  ),
                if (widget.role != 'pharmacy' &&
                    widget.role != 'pharmacy_owner') ...[
                  ListTile(
                    leading: Icon(
                      Icons.person_outline_rounded,
                      color: AppColors.accentOn(context),
                    ),
                    title: Text(AppStrings.text(context, 'settings.edit_profile')),
                    subtitle: Text(
                      tr('আপনার প্রোফাইল তথ্য দেখুন ও সম্পাদনা করুন', 'See and edit your profile'),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => EditProfileScreen(authService: _auth),
                      ),
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: Icon(
                      Icons.receipt_long_rounded,
                      color: AppColors.accentOn(context),
                    ),
                    title: Text(
                      AppStrings.text(context, 'settings.payment_history'),
                    ),
                    subtitle: Text(tr('স্যান্ডবক্স, আসল লেনদেন নয়', 'Sandbox, no real transactions')),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => PaymentHistoryScreen(service: _demo),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 12),
            _sectionCard(
              context,
              children: [
                ListTile(
                  leading: Icon(
                    Icons.language_outlined,
                    color: AppColors.accentOn(context),
                  ),
                  title: Text(AppStrings.text(context, 'settings.language')),
                  subtitle:
                      Text(_locale.languageCode == 'bn' ? 'বাংলা' : 'English'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: _toggleLanguage,
                ),
                const Divider(height: 1),
                SwitchListTile(
                  activeThumbColor: AppColors.primaryTeal,
                  title: Text(AppStrings.text(context, 'settings.notifications')),
                  value: _notifications,
                  onChanged: (value) => setState(() => _notifications = value),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  key: const ValueKey('settings.dark_mode'),
                  activeThumbColor: AppColors.primaryTeal,
                  title: Text(tr('গাঢ় থিম', 'Dark mode')),
                  subtitle: Text(
                    tr('এই ডিভাইসে সংরক্ষিত', 'Saved on this device'),
                  ),
                  value: appThemeController.isDarkMode,
                  onChanged: _setDarkMode,
                ),
              ],
            ),
            const SizedBox(height: 14),
            ElevatedButton(
              onPressed: _saveSettings,
              child: Text(AppStrings.text(context, 'settings.save')),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _changePassword,
                    child: Text(
                      _locale.languageCode == 'bn'
                          ? 'পাসওয়ার্ড পরিবর্তন'
                          : 'Change password',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: _forgotPassword,
                    child: Text(
                      _locale.languageCode == 'bn'
                          ? 'পাসওয়ার্ড ভুলে গেছেন?'
                          : 'Forgot password?',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _sectionCard(
              context,
              children: [
                _legalEntry(
                  context,
                  tr('গোপনীয়তা নীতি', 'Privacy Policy'),
                  LegalDocumentType.privacy,
                  Icons.privacy_tip_outlined,
                ),
                const Divider(height: 1),
                _legalEntry(
                  context,
                  tr('ব্যবহারের শর্তাবলি', 'Terms'),
                  LegalDocumentType.terms,
                  Icons.description_outlined,
                ),
                const Divider(height: 1),
                _legalEntry(
                  context,
                  tr('চিকিৎসা সংক্রান্ত সতর্কতা', 'Medical Disclaimer'),
                  LegalDocumentType.medicalDisclaimer,
                  Icons.medical_information_outlined,
                ),
              ],
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.emergencyCoral,
                side: BorderSide(
                  color: AppColors.emergencyCoral.withValues(alpha: 0.45),
                ),
              ),
              onPressed: _deleteAccount,
              child: Text(
                _locale.languageCode == 'bn'
                    ? 'অ্যাকাউন্ট মুছুন'
                    : 'Delete account',
              ),
            ),
            if (widget.role == 'patient') ...[
              const SizedBox(height: 20),
              Text(
                AppStrings.text(context, 'more.title'),
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              _sectionCard(
                context,
                children: [
                  _moreEntry(
                    context,
                    AppStrings.text(context, 'settings.orders'),
                    Icons.shopping_bag_outlined,
                    const OrdersScreen(),
                  ),
                  const Divider(height: 1),
                  _moreEntry(
                    context,
                    AppStrings.text(context, 'home.reminders'),
                    Icons.alarm_outlined,
                    const MedicineReminderScreen(),
                  ),
                  const Divider(height: 1),
                  _moreEntry(
                    context,
                    AppStrings.text(context, 'activity.title'),
                    Icons.history_rounded,
                    const MyActivityScreen(),
                  ),
                  const Divider(height: 1),
                  _moreEntry(
                    context,
                    AppStrings.text(context, 'appointments.title'),
                    Icons.event_note_outlined,
                    AppointmentsScreen(service: _demo),
                  ),
                  const Divider(height: 1),
                  _moreEntry(
                    context,
                    AppStrings.text(context, 'settings.notifications_page'),
                    Icons.notifications_none_rounded,
                    const NotificationsScreen(),
                  ),
                  const Divider(height: 1),
                  _moreEntry(
                    context,
                    AppStrings.text(context, 'settings.blood'),
                    Icons.bloodtype_outlined,
                    BloodRequestScreen(service: _demo),
                  ),
                  const Divider(height: 1),
                  _moreEntry(
                    context,
                    AppStrings.text(context, 'settings.sos'),
                    Icons.emergency_outlined,
                    SosScreen(service: _demo),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 20),
            ElevatedButton.icon(
              key: const ValueKey('settings.logout'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.emergencyCoral,
                foregroundColor: Colors.white,
                minimumSize: const Size(double.infinity, 52),
              ),
              onPressed: _logout,
              icon: const Icon(Icons.logout_rounded),
              label: Text(tr('লগআউট', 'Logout')),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  Widget _sectionCard(BuildContext context, {required List<Widget> children}) {
    return GlassCard(
      padding: EdgeInsets.zero,
      borderRadius: 20,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: children,
      ),
    );
  }

  Widget _moreEntry(
    BuildContext context,
    String title,
    IconData icon,
    Widget screen,
  ) {
    return ListTile(
      leading: Icon(icon, color: AppColors.accentOn(context)),
      title: Text(title),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => screen),
      ),
    );
  }

  Widget _legalEntry(
    BuildContext context,
    String title,
    LegalDocumentType type,
    IconData icon,
  ) {
    return ListTile(
      leading: Icon(icon, color: AppColors.accentOn(context)),
      title: Text(title),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => LegalDocumentScreen(type: type),
        ),
      ),
    );
  }
}

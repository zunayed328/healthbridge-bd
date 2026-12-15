import 'package:flutter/material.dart';
import '../../shared/localization/app_locale_controller.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/widgets/glass_components.dart';
import '../../shared/widgets/responsive_layout.dart';
import '../../shared/widgets/app_locale_toggle.dart';
import '../../core/services/auth_service.dart';
import '../../core/utils/api_error_message.dart';
import '../prescription/prescription_scan_demo_screen.dart';
import 'otp_demo_screen.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  final AuthService? authService;

  const LoginScreen({super.key, this.authService});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  late final _authService = widget.authService ?? AuthService();
  String _selectedRole = 'patient';

  bool get _isBengali => appLocaleController.languageCode == 'bn';

  String _text(String bengali, String english) =>
      _isBengali ? bengali : english;

  @override
  void initState() {
    super.initState();
    appLocaleController.addListener(_onLocaleChanged);
  }

  void _onLocaleChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    appLocaleController.removeListener(_onLocaleChanged);
    _phoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _sendOtp() async {
    if (!_formKey.currentState!.validate()) return;
    try {
      await _authService.login(
        email: _phoneController.text.trim(),
        password: _passwordController.text,
      );
      final user = await _authService.getMe();
      final role = user['role'] is Map
          ? (user['role']['name']?.toString() ?? 'patient')
          : 'patient';
      if (role != _selectedRole) {
        await _authService.logout();
        throw Exception(
          _text(
            'এই অ্যাকাউন্টের ভূমিকা নির্বাচনের সাথে মেলে না',
            'This account does not match the selected role',
          ),
        );
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ApiErrorMessage.clean(
              error,
              fallback: _text(
                'প্রবেশ করা যায়নি। আবার চেষ্টা করুন।',
                'Could not sign in. Please try again.',
              ),
            ),
          ),
        ),
      );
      return;
    }
    if (!mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => OtpDemoScreen(email: _phoneController.text.trim()),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ResponsivePageContainer(
        child: SafeArea(
          child: Form(
            key: _formKey,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildTopBar(),
                  const SizedBox(height: 16),
                  _buildWelcomeWave(),
                  const SizedBox(height: 14),
                  _buildInfoBanner(),
                  const SizedBox(height: 20),
                  _buildRoleHeading(),
                  const SizedBox(height: 10),
                  _buildRoleSelector(),
                  const SizedBox(height: 18),
                  _buildSignInCard(),
                  const SizedBox(height: 12),
                  _buildShortcutCards(),
                  const SizedBox(height: 24),
                  _buildFooter(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Row(
      children: [
        const HealthBridgeBackButton(),
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [AppColors.primaryTeal, AppColors.emeraldAccent],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(13),
          ),
          child: const Icon(
            Icons.health_and_safety_rounded,
            color: Colors.white,
            size: 24,
          ),
        ),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'HealthBridge',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: isDark ? Colors.white : AppColors.primaryTealDark,
              ),
            ),
            Text(
              'BANGLADESH',
              style: theme.textTheme.labelSmall?.copyWith(
                fontSize: 9.5,
                letterSpacing: 1.2,
              ),
            ),
          ],
        ),
        const Spacer(),
        const AppLocaleToggle(),
      ],
    );
  }

  Widget _buildWelcomeWave() {
    final theme = Theme.of(context);
    return LiquidWaveHeader(
      borderRadius: 24,
      padding: const EdgeInsets.all(18),
      child: Row(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.20),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
            ),
            child: const Icon(
              Icons.health_and_safety_rounded,
              color: Colors.white,
              size: 36,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _text(
                    'আপনার স্বাস্থ্য আমাদের দায়িত্ব',
                    'Your health is our responsibility',
                  ),
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _text(
                    'ডিজিটাল স্বাস্থ্য কার্ড প্ল্যাটফর্ম · মুহূর্তেই প্রেসক্রিপশন ও অ্যাপয়েন্টমেন্ট',
                    'Digital health card platform · prescriptions and appointments in one place',
                  ),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: Colors.white.withValues(alpha: 0.90),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoBanner() {
    return GlassNotificationBanner.success(
      icon: Icons.verified_user_outlined,
      title: _text('ডিজিটাল স্বাস্থ্য কার্ড প্ল্যাটফর্ম', 'Digital health card'),
      message: _text(
        'মুহূর্তেই প্রেসক্রিপশন ও অ্যাপয়েন্টমেন্ট এক ছাতার নিচে',
        'Prescriptions and appointments in one place',
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
    );
  }

  Widget _buildRoleHeading() {
    final theme = Theme.of(context);
    return Row(
      children: [
        Text(
          _text('আপনি কে?', 'Select your role'),
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(width: 9),
        StatusPillBadge(
          label: _text('ডেমো নির্বাচন', 'Sample roles'),
          type: StatusPillType.verified,
          showDot: false,
          compact: true,
        ),
      ],
    );
  }

  Widget _buildRoleSelector() {
    final roles = [
      (
        'patient',
        _text('রোগী', 'Patient'),
        _text('স্বাস্থ্যসেবা নিন', 'Get care'),
        Icons.person_outline_rounded,
      ),
      (
        'doctor',
        _text('ডাক্তার', 'Doctor'),
        _text('পরামর্শ দিন', 'Provide care'),
        Icons.medical_services_outlined,
      ),
      (
        'pharmacy',
        _text('ফার্মেসি', 'Pharmacy'),
        _text('ওষুধ সরবরাহ', 'Supply medicine'),
        Icons.local_pharmacy_outlined,
      ),
      (
        'admin',
        _text('অ্যাডমিন', 'Admin'),
        _text('পর্যালোচনা', 'Review'),
        Icons.admin_panel_settings_outlined,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) => Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          for (final role in roles)
            SizedBox(
              width: (constraints.maxWidth - 10) / 2,
              child: _RoleCard(
                label: role.$2,
                subtitle: role.$3,
                icon: role.$4,
                selected: _selectedRole == role.$1,
                onTap: () => setState(() => _selectedRole = role.$1),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSignInCard() {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
      borderRadius: 22,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.alternate_email_rounded,
                color: AppColors.primaryTeal,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _text('ইমেইল দিয়ে প্রবেশ করুন', 'Sign in with email'),
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            _text(
              'আপনার নিবন্ধিত ইমেইল ও পাসওয়ার্ড দিন। OTP একটি ডেমো কোড।',
              'Enter your registered email and password. OTP is a demo code.',
            ),
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _phoneController,
            keyboardType: TextInputType.emailAddress,
            style: theme.textTheme.bodyLarge,
            decoration: InputDecoration(
              counterText: '',
              prefixIcon: const Icon(Icons.email_outlined),
              hintText: _text('নিবন্ধিত ইমেইল', 'Registered email'),
            ),
            validator: (value) {
              final email = value?.trim() ?? '';
              if (!email.contains('@')) {
                return _text('সঠিক ইমেইল দিন', 'Enter a valid email');
              }
              return null;
            },
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _passwordController,
            obscureText: true,
            decoration: InputDecoration(
              labelText: _text('পাসওয়ার্ড', 'Password'),
              prefixIcon: const Icon(Icons.lock_outline),
            ),
            validator: (value) =>
                (value == null || value.isEmpty)
                    ? _text('পাসওয়ার্ড দিন', 'Enter your password')
                    : null,
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              const Icon(
                Icons.lock_outline_rounded,
                size: 15,
                color: AppColors.emeraldAccent,
              ),
              const SizedBox(width: 6),
              Text(
                _text('OTP একটি ডেমো কোড', 'OTP is a demo code'),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: isDark ? Colors.white70 : AppColors.slateMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: _sendOtp,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(_text('OTP পাঠান', 'Send OTP')),
                const SizedBox(width: 8),
                const Icon(Icons.arrow_forward_rounded, size: 19),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _buildRegisterLink(),
        ],
      ),
    );
  }

  Widget _buildRegisterLink() {
    final theme = Theme.of(context);
    return InkWell(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const RegisterScreen()),
      ),
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              _text('নতুন? এখনই অ্যাকাউন্ট তৈরি করুন', 'New? Create an account'),
              style: theme.textTheme.labelLarge?.copyWith(
                color: AppColors.primaryTeal,
              ),
            ),
            const SizedBox(width: 5),
            const Icon(
              Icons.arrow_forward_rounded,
              size: 16,
              color: AppColors.primaryTeal,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildShortcutCards() {
    return GlassCard(
      padding: const EdgeInsets.all(12),
      borderRadius: 18,
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => const PrescriptionScanDemoScreen(),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.amberWarmLight,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.description_outlined,
              color: AppColors.amberWarmDark,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              _text('ই-প্রেসক্রিপশন', 'E-Prescriptions'),
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ),
          StatusPillBadge(
            label: _text('নমুনা', 'Sample'),
            type: StatusPillType.pending,
            showDot: false,
            compact: true,
          ),
        ],
      ),
    );
  }

  Widget _buildFooter() {
    final theme = Theme.of(context);
    final labels = _isBengali
        ? ['ব্যবহারের শর্তাবলী', 'গোপনীয়তা নীতি', 'সাহায্য কেন্দ্র']
        : ['Terms of use', 'Privacy policy', 'Help center'];
    return Column(
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (var index = 0; index < labels.length; index++) ...[
              if (index > 0) Text(' • ', style: theme.textTheme.bodySmall),
              Text(labels[index], style: theme.textTheme.bodySmall),
            ],
          ],
        ),
        const SizedBox(height: 5),
        Text(
          'BUBT capstone prototype',
          style: theme.textTheme.labelSmall,
        ),
      ],
    );
  }
}

class _RoleCard extends StatelessWidget {
  const _RoleCard({
    required this.label,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return GlassCard(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      borderRadius: 18,
      tintColor: selected
          ? (isDark
              ? AppColors.primaryTeal.withValues(alpha: 0.28)
              : AppColors.primaryTealLight.withValues(alpha: 0.90))
          : null,
      borderColor: selected
          ? AppColors.primaryTeal
          : (isDark ? AppColors.glassBorderDark : null),
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: selected
                  ? AppColors.primaryTeal
                  : (isDark
                      ? Colors.white.withValues(alpha: 0.08)
                      : AppColors.iceCanvas),
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              size: 22,
              color: selected
                  ? Colors.white
                  : (isDark ? Colors.white70 : AppColors.slateMuted),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: selected && !isDark ? AppColors.primaryTealDark : null,
            ),
          ),
          Text(
            subtitle,
            style: theme.textTheme.labelSmall,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

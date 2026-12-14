import 'package:flutter/material.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/widgets/glass_components.dart';
import '../../shared/widgets/responsive_layout.dart';
import '../../core/services/auth_service.dart';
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
  String _selectedRole = 'রোগী';

  @override
  void dispose() {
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
      const selectedRoles = {
        'রোগী': 'patient',
        'ডাক্তার': 'doctor',
        'ফার্মেসি': 'pharmacy',
        'অ্যাডমিন': 'admin',
      };
      if (role != selectedRoles[_selectedRole]) {
        await _authService.logout();
        throw Exception('এই অ্যাকাউন্টের ভূমিকা নির্বাচনের সাথে মেলে না');
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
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
        const StatusPillBadge(
          label: 'বাং | EN',
          type: StatusPillType.verified,
          icon: Icons.translate_rounded,
          compact: true,
        ),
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
                  'আপনার স্বাস্থ্য আমাদের দায়িত্ব',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'ডিজিটাল স্বাস্থ্য কার্ড প্ল্যাটফর্ম · মুহূর্তেই প্রেসক্রিপশন ও অ্যাপয়েন্টমেন্ট',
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
    return const GlassNotificationBanner.success(
      icon: Icons.verified_user_outlined,
      title: 'ডিজিটাল স্বাস্থ্য কার্ড প্ল্যাটফর্ম',
      message: 'মুহূর্তেই প্রেসক্রিপশন ও অ্যাপয়েন্টমেন্ট এক ছাতার নিচে',
      padding: EdgeInsets.symmetric(horizontal: 14, vertical: 11),
    );
  }

  Widget _buildRoleHeading() {
    final theme = Theme.of(context);
    return Row(
      children: [
        Text(
          'আপনি কে? / Select role',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(width: 9),
        const StatusPillBadge(
          label: 'ডেমো নির্বাচন',
          type: StatusPillType.verified,
          showDot: false,
          compact: true,
        ),
      ],
    );
  }

  Widget _buildRoleSelector() {
    const roles = [
      ('রোগী', 'স্বাস্থ্যসেবা নিন', Icons.person_outline_rounded),
      ('ডাক্তার', 'পরামর্শ দিন', Icons.medical_services_outlined),
      ('ফার্মেসি', 'ওষুধ সরবরাহ', Icons.local_pharmacy_outlined),
      ('অ্যাডমিন', 'পর্যালোচনা', Icons.admin_panel_settings_outlined),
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
                label: role.$1,
                subtitle: role.$2,
                icon: role.$3,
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
                  'ইমেইল দিয়ে প্রবেশ করুন / Sign in with email',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'আপনার নিবন্ধিত ইমেইল ও পাসওয়ার্ড দিন। OTP একটি ডেমো কোড।',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _phoneController,
            keyboardType: TextInputType.emailAddress,
            style: theme.textTheme.bodyLarge,
            decoration: const InputDecoration(
              counterText: '',
              prefixIcon: Icon(Icons.email_outlined),
              hintText: 'নিবন্ধিত ইমেইল / email@example.com',
            ),
            validator: (value) {
              final email = value?.trim() ?? '';
              if (!email.contains('@')) return 'সঠিক ইমেইল দিন';
              return null;
            },
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _passwordController,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: 'পাসওয়ার্ড / Password',
              prefixIcon: Icon(Icons.lock_outline),
            ),
            validator: (value) =>
                (value == null || value.isEmpty) ? 'পাসওয়ার্ড দিন' : null,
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
                'OTP একটি ডেমো কোড',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: isDark ? Colors.white70 : AppColors.slateMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: _sendOtp,
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('OTP পাঠান'),
                SizedBox(width: 8),
                Icon(Icons.arrow_forward_rounded, size: 19),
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
              'নতুন? এখনই অ্যাকাউন্ট তৈরি করুন',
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
              'ই-প্রেসক্রিপশন',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ),
          const StatusPillBadge(
            label: 'ডেমো',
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
    const labels = ['ব্যবহারের শর্তাবলী', 'গোপনীয়তা নীতি', 'সাহায্য কেন্দ্র'];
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

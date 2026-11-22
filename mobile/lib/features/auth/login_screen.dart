import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../shared/theme/app_colors.dart';
import '../../core/services/auth_service.dart';
import 'otp_demo_screen.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _authService = AuthService();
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
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(error.toString().replaceFirst('Exception: ', ''))),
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

  void _showComingSoon() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('শীঘ্রই আসছে')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildTopBar(),
                const SizedBox(height: 20),
                _buildHero(),
                const SizedBox(height: 16),
                _buildInfoCard(),
                const SizedBox(height: 22),
                _buildRoleHeading(),
                const SizedBox(height: 10),
                _buildRoleSelector(),
                const SizedBox(height: 18),
                _buildPhoneCard(),
                const SizedBox(height: 12),
                _buildShortcutCards(),
                const SizedBox(height: 24),
                _buildFooter(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  TextStyle _bengaliStyle({
    double? fontSize,
    FontWeight? fontWeight,
    Color? color,
  }) {
    return GoogleFonts.notoSansBengali(
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
    );
  }

  Widget _buildTopBar() {
    return Row(
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: AppColors.primaryLight,
            borderRadius: BorderRadius.circular(13),
          ),
          child: const Icon(Icons.health_and_safety,
              color: AppColors.primary, size: 27),
        ),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'HealthBridge',
              style: GoogleFonts.poppins(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: AppColors.primaryDark,
              ),
            ),
            Text(
              'BANGLADESH',
              style: GoogleFonts.poppins(
                fontSize: 9,
                letterSpacing: 1.2,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
        const Spacer(),
        InkWell(
          onTap: _showComingSoon,
          borderRadius: BorderRadius.circular(18),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: AppColors.card,
              border: Border.all(color: AppColors.border),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Text(
              'বাং | EN',
              style: _bengaliStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppColors.primaryDark,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHero() {
    return Column(
      children: [
        SizedBox(
          width: 156,
          height: 156,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: 156,
                height: 156,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.primary.withValues(alpha: .07),
                ),
              ),
              Container(
                width: 122,
                height: 122,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.primary.withValues(alpha: .13),
                ),
              ),
              Container(
                width: 88,
                height: 88,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.primaryLight,
                ),
                child: const Icon(Icons.health_and_safety,
                    color: AppColors.primary, size: 58),
              ),
              Positioned(
                right: 25,
                bottom: 25,
                child: Container(
                  padding: const EdgeInsets.all(3),
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white,
                  ),
                  child: const Icon(Icons.check_circle,
                      color: AppColors.success, size: 22),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 2),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'আপনার স্বাস্থ্য আমাদের দায়িত্ব',
              style:
                  _bengaliStyle(fontSize: 14, color: AppColors.textSecondary),
            ),
            const SizedBox(width: 5),
            const Icon(Icons.circle, color: AppColors.success, size: 7),
          ],
        ),
      ],
    );
  }

  Widget _buildInfoCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.successLight,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.dashboard_customize_outlined,
                color: AppColors.success),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'ডিজিটাল স্বাস্থ্য কার্ড প্ল্যাটফর্ম',
                  style:
                      _bengaliStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  'মুহূর্তেই প্রেসক্রিপশন ও অ্যাপয়েন্টমেন্ট এক ছাতার নিচে',
                  style: _bengaliStyle(
                      fontSize: 11, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRoleHeading() {
    return Row(
      children: [
        Text('আপনি কে?',
            style: _bengaliStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        const SizedBox(width: 9),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: AppColors.primaryLight,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            'ভূমিকা নির্বাচন',
            style: _bengaliStyle(fontSize: 10, color: AppColors.primaryDark),
          ),
        ),
        const Spacer(),
        InkWell(
          onTap: _showComingSoon,
          child: Text(
            'সহায়তা',
            style: _bengaliStyle(fontSize: 12, color: AppColors.primary),
          ),
        ),
      ],
    );
  }

  Widget _buildRoleSelector() {
    const roles = [
      ('রোগী', 'স্বাস্থ্যসেবা নিন', Icons.person_outline),
      ('ডাক্তার', 'পরামর্শ দিন', Icons.medical_services_outlined),
      ('ফার্মেসি', 'ওষুধ সরবরাহ', Icons.local_pharmacy_outlined),
    ];

    return Row(
      children: [
        for (var index = 0; index < roles.length; index++) ...[
          Expanded(
            child: _RoleCard(
              label: roles[index].$1,
              subtitle: roles[index].$2,
              icon: roles[index].$3,
              selected: _selectedRole == roles[index].$1,
              onTap: () => setState(() => _selectedRole = roles[index].$1),
            ),
          ),
          if (index < roles.length - 1) const SizedBox(width: 8),
        ],
      ],
    );
  }

  Widget _buildPhoneCard() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.phone_android,
                  color: AppColors.primary, size: 20),
              const SizedBox(width: 8),
              Text(
                'মোবাইল নম্বর দিয়ে প্রবেশ করুন',
                style: _bengaliStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            'আপনার ১০ ডিজিটের সক্রিয় ফোন নম্বরটি লিখুন। আমরা ৬ ডিজিটের কোড পাঠাব।',
            style: _bengaliStyle(fontSize: 11, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _phoneController,
            keyboardType: TextInputType.emailAddress,
            style: _bengaliStyle(fontSize: 16, color: AppColors.textPrimary),
            decoration: InputDecoration(
              counterText: '',
              prefixIcon: Padding(
                padding: const EdgeInsets.only(left: 10, right: 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('🇧🇩', style: TextStyle(fontSize: 17)),
                    const SizedBox(width: 5),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 5),
                      decoration: BoxDecoration(
                        color: AppColors.primaryLight,
                        borderRadius: BorderRadius.circular(7),
                      ),
                      child: Text(
                        '+৮৮০',
                        style: _bengaliStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primaryDark,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              suffixIcon: const Icon(Icons.dialpad_outlined,
                  color: AppColors.textSecondary),
              hintText: 'email@example.com',
              hintStyle: _bengaliStyle(color: AppColors.textHint),
            ),
            validator: (value) {
              final email = value?.trim() ?? '';
              if (!email.contains('@')) return 'সঠিক ইমেইল দিন';
              return null;
            },
          ),
          const SizedBox(height: 8),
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
          const SizedBox(height: 5),
          Row(
            children: [
              const Icon(Icons.lock_outline,
                  size: 14, color: AppColors.success),
              const SizedBox(width: 4),
              Text(
                'নম্বরটি সম্পূর্ণ নিরাপদ থাকবে',
                style:
                    _bengaliStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ElevatedButton(
            onPressed: _sendOtp,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'OTP পাঠান',
                  style: _bengaliStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(Icons.arrow_forward, size: 19, color: Colors.white),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Expanded(child: Divider()),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Text(
                  'অথবা',
                  style: _bengaliStyle(
                      fontSize: 11, color: AppColors.textSecondary),
                ),
              ),
              const Expanded(child: Divider()),
            ],
          ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: _showComingSoon,
            style: TextButton.styleFrom(
              backgroundColor: AppColors.background,
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'G',
                  style: GoogleFonts.poppins(
                    fontSize: 21,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF4285F4),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'Google দিয়ে এগিয়ে যান',
                  style: _bengaliStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          _buildRegisterLink(),
        ],
      ),
    );
  }

  Widget _buildRegisterLink() {
    return InkWell(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const RegisterScreen()),
      ),
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'নতুন? এখনই অ্যাকাউন্ট তৈরি করুন',
              style: _bengaliStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(width: 5),
            const Icon(Icons.arrow_forward, size: 16, color: AppColors.primary),
          ],
        ),
      ),
    );
  }

  Widget _buildShortcutCards() {
    return Row(
      children: [
        Expanded(
          child: _ShortcutCard(
            title: 'জরুরি অ্যাম্বুলেন্স',
            icon: Icons.emergency_outlined,
            color: AppColors.success,
            onTap: _showComingSoon,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _ShortcutCard(
            title: 'ই-প্রেসক্রিপশন',
            icon: Icons.description_outlined,
            color: AppColors.warning,
            onTap: _showComingSoon,
          ),
        ),
      ],
    );
  }

  Widget _buildFooter() {
    const labels = ['ব্যবহারের শর্তাবলী', 'গোপনীয়তা নীতি', 'সাহায্য কেন্দ্র'];
    return Column(
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (var index = 0; index < labels.length; index++) ...[
              if (index > 0)
                Text(
                  ' • ',
                  style: _bengaliStyle(
                      fontSize: 11, color: AppColors.textSecondary),
                ),
              InkWell(
                onTap: _showComingSoon,
                child: Text(
                  labels[index],
                  style: _bengaliStyle(
                      fontSize: 11, color: AppColors.textSecondary),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 5),
        Text(
          'BUBT capstone prototype',
          style:
              GoogleFonts.poppins(fontSize: 10, color: AppColors.textSecondary),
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
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        decoration: BoxDecoration(
          color: selected ? AppColors.primaryLight : AppColors.card,
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.border,
            width: selected ? 1.5 : 1,
          ),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: selected ? Colors.white : Colors.transparent,
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                size: 24,
                color: selected ? AppColors.primary : AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: GoogleFonts.notoSansBengali(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: selected ? AppColors.primaryDark : AppColors.textPrimary,
              ),
            ),
            Text(
              subtitle,
              style: GoogleFonts.notoSansBengali(
                fontSize: 9,
                color: AppColors.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _ShortcutCard extends StatelessWidget {
  const _ShortcutCard({
    required this.title,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String title;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(
          color: color.withValues(alpha: .09),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: .25)),
        ),
        child: Row(
          children: [
            Icon(icon, color: color, size: 23),
            const SizedBox(width: 7),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.notoSansBengali(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Text(
                      'শীঘ্রই',
                      style: _shortcutTagStyle(),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  TextStyle _shortcutTagStyle() {
    return GoogleFonts.notoSansBengali(
      fontSize: 8,
      fontWeight: FontWeight.w600,
      color: Colors.white,
    );
  }
}

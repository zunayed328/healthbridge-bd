import 'package:flutter/material.dart';
import '../../core/services/auth_service.dart';
import '../../shared/localization/app_locale_controller.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/widgets/glass_components.dart';
import '../../shared/widgets/responsive_layout.dart';
import '../../shared/widgets/app_locale_toggle.dart';
import 'otp_demo_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _fullNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _authService = AuthService();
  bool _isLoading = false;
  bool _obscurePassword = true;
  String? _error;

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

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;

    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final registration = await _authService.register(
        email: _emailController.text.trim(),
        password: _passwordController.text,
        fullName: _fullNameController.text.trim(),
        phoneNumber: _phoneController.text.trim(),
      );
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => OtpDemoScreen(
            email: _emailController.text.trim(),
            autoSendOnOpen: false,
            registrationFlow: true,
            initialResendSeconds:
                registration['resend_after_seconds'] as int? ?? 60,
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = _cleanErrorMessage(error);
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  String _cleanErrorMessage(Object error) {
    final message = error.toString();
    return message.startsWith('Exception: ')
        ? message.substring('Exception: '.length)
        : message;
  }

  @override
  void dispose() {
    appLocaleController.removeListener(_onLocaleChanged);
    _fullNameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: const HealthBridgeBackButton(),
        title: Text(_text('অ্যাকাউন্ট তৈরি', 'Create account')),
        actions: const [AppLocaleToggle()],
      ),
      body: ResponsivePageContainer(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildHeader(),
                  const SizedBox(height: 14),
                  GlassNotificationBanner.info(
                    icon: Icons.admin_panel_settings_outlined,
                    message: _text(
                      'ডাক্তার ও ফার্মেসি অ্যাকাউন্ট প্রশাসকের মাধ্যমে তৈরি হয়।',
                      'Doctor and Pharmacy accounts are provisioned by an administrator.',
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                  ),
                  const SizedBox(height: 16),
                  GlassCard(
                    padding: const EdgeInsets.all(18),
                    borderRadius: 22,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildFullNameField(),
                        const SizedBox(height: 14),
                        _buildEmailField(),
                        const SizedBox(height: 14),
                        _buildPhoneField(),
                        const SizedBox(height: 14),
                        _buildPasswordField(),
                        if (_error != null) ...[
                          const SizedBox(height: 14),
                          GlassNotificationBanner.emergency(
                            message: _error!,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                          ),
                        ],
                        const SizedBox(height: 20),
                        _buildRegisterButton(),
                        const SizedBox(height: 10),
                        _buildLoginLink(),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    final theme = Theme.of(context);
    return LiquidWaveHeader(
      borderRadius: 22,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.20),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.person_add_alt_1_rounded,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _text('HealthBridge BD-তে যোগ দিন', 'Join HealthBridge BD'),
                      style: theme.textTheme.headlineSmall?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      _text(
                        'আপনার রোগী অ্যাকাউন্ট তৈরি করুন',
                        'Create your patient account',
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
        ],
      ),
    );
  }

  Widget _buildFullNameField() {
    return TextFormField(
      controller: _fullNameController,
      textCapitalization: TextCapitalization.words,
      textInputAction: TextInputAction.next,
      decoration: InputDecoration(
        labelText: _text('পূর্ণ নাম', 'Full name'),
        prefixIcon: const Icon(Icons.person_outline),
      ),
      validator: (value) {
        if ((value?.trim() ?? '').isEmpty) {
          return _text('আপনার পূর্ণ নাম লিখুন', 'Enter your full name');
        }
        return null;
      },
    );
  }

  Widget _buildEmailField() {
    return TextFormField(
      controller: _emailController,
      keyboardType: TextInputType.emailAddress,
      textInputAction: TextInputAction.next,
      decoration: InputDecoration(
        labelText: _text('ইমেইল', 'Email'),
        prefixIcon: const Icon(Icons.email_outlined),
      ),
      validator: (value) {
        final email = value?.trim() ?? '';
        if (email.isEmpty) return _text('ইমেইল লিখুন', 'Enter your email');
        if (!email.contains('@')) {
          return _text('সঠিক ইমেইল লিখুন', 'Enter a valid email');
        }
        return null;
      },
    );
  }

  Widget _buildPhoneField() {
    return TextFormField(
      controller: _phoneController,
      keyboardType: TextInputType.phone,
      textInputAction: TextInputAction.next,
      decoration: InputDecoration(
        labelText: _text('মোবাইল নম্বর', 'Mobile number'),
        prefixIcon: const Icon(Icons.phone_outlined),
      ),
      validator: (value) {
        try {
          AuthService.normalizeBangladeshPhone(value ?? '');
          return null;
        } on Exception {
          return _text(
            'বাংলাদেশের বৈধ মোবাইল নম্বর দিন',
            'Enter a valid Bangladesh mobile number',
          );
        }
      },
    );
  }

  Widget _buildPasswordField() {
    return TextFormField(
      controller: _passwordController,
      obscureText: _obscurePassword,
      textInputAction: TextInputAction.done,
      onFieldSubmitted: (_) => _register(),
      decoration: InputDecoration(
        labelText: _text('পাসওয়ার্ড', 'Password'),
        prefixIcon: const Icon(Icons.lock_outline),
        suffixIcon: IconButton(
          tooltip: _obscurePassword
              ? _text('পাসওয়ার্ড দেখুন', 'Show password')
              : _text('পাসওয়ার্ড লুকান', 'Hide password'),
          icon: Icon(
            _obscurePassword
                ? Icons.visibility_outlined
                : Icons.visibility_off_outlined,
          ),
          onPressed: () {
            setState(() {
              _obscurePassword = !_obscurePassword;
            });
          },
        ),
      ),
      validator: (value) {
        if ((value ?? '').isEmpty) {
          return _text('পাসওয়ার্ড লিখুন', 'Enter a password');
        }
        if ((value ?? '').length < 6) {
          return _text(
            'পাসওয়ার্ড কমপক্ষে ৬ অক্ষরের হতে হবে',
            'Password must be at least 6 characters',
          );
        }
        return null;
      },
    );
  }

  Widget _buildRegisterButton() {
    return ElevatedButton(
      onPressed: _isLoading ? null : _register,
      child: _isLoading
          ? const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: Colors.white,
              ),
            )
          : Text(_text('নিবন্ধন করুন', 'Register')),
    );
  }

  Widget _buildLoginLink() {
    final theme = Theme.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          _text('আগে থেকেই অ্যাকাউন্ট আছে?', 'Already have an account?'),
          style: theme.textTheme.bodySmall,
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(
            _text('প্রবেশ', 'Login'),
            style: const TextStyle(color: AppColors.primaryTeal),
          ),
        ),
      ],
    );
  }
}

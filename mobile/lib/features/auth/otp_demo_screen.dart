import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../main.dart';
import '../../core/services/auth_service.dart';
import '../../core/utils/api_error_message.dart';
import '../../shared/localization/app_locale_controller.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/widgets/glass_components.dart';
import '../../shared/widgets/desktop_shell.dart';
import 'auth_page_frame.dart';
import '../../shared/widgets/app_locale_toggle.dart';
import 'login_screen.dart';

class OtpDemoScreen extends StatefulWidget {
  final String email;
  final AuthService? authService;
  final bool autoSendOnOpen;
  final bool registrationFlow;
  final String initialRole;
  final int initialResendSeconds;

  const OtpDemoScreen({
    super.key,
    this.email = 'demo@healthbridge.local',
    this.authService,
    this.autoSendOnOpen = true,
    this.registrationFlow = false,
    this.initialRole = 'patient',
    this.initialResendSeconds = 0,
  });

  @override
  State<OtpDemoScreen> createState() => _OtpDemoScreenState();
}

class _OtpDemoScreenState extends State<OtpDemoScreen> {
  final _controllers = List.generate(6, (_) => TextEditingController());
  final _focusNodes = List.generate(6, (_) => FocusNode());
  late final AuthService _auth = widget.authService ?? AuthService();
  String? _sendError;
  int _seconds = 0;
  bool _sending = false;
  Timer? _timer;

  bool get _isBengali => appLocaleController.languageCode == 'bn';

  String _text(String bengali, String english) =>
      _isBengali ? bengali : english;

  @override
  void initState() {
    super.initState();
    appLocaleController.addListener(_onLocaleChanged);
    if (widget.autoSendOnOpen) {
      _send();
    } else {
      _startCooldown(widget.initialResendSeconds);
    }
  }

  void _onLocaleChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _send() async {
    _timer?.cancel();
    setState(() {
      _sending = true;
      _sendError = null;
      for (final controller in _controllers) {
        controller.clear();
      }
    });
    try {
      final response = await _auth.sendOtp(widget.email);
      if (!mounted) return;
      setState(() {
        _sending = false;
      });
      _startCooldown(
        (response['resend_after_seconds'] as num?)?.toInt() ?? 60,
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _sendError = ApiErrorMessage.clean(
          error,
          fallback: _isBengali
              ? 'OTP পাঠানো যায়নি। সংযোগ পরীক্ষা করে আবার চেষ্টা করুন।'
              : 'Could not send OTP. Check your connection and try again.',
        );
        _sending = false;
        _seconds = 0;
      });
    }
  }

  void _startCooldown(int seconds) {
    _timer?.cancel();
    setState(() => _seconds = seconds);
    if (seconds <= 0) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || _seconds <= 1) {
        timer.cancel();
        if (mounted) setState(() => _seconds = 0);
        return;
      }
      setState(() => _seconds--);
    });
  }

  @override
  void dispose() {
    appLocaleController.removeListener(_onLocaleChanged);
    _timer?.cancel();
    for (final controller in _controllers) {
      controller.dispose();
    }
    for (final node in _focusNodes) {
      node.dispose();
    }
    super.dispose();
  }

  /// Handles one typed digit as well as a pasted or autofilled code.
  void _onDigits(int index, String value) {
    if (value.length <= 1) {
      if (value.isNotEmpty && index < _controllers.length - 1) {
        _focusNodes[index + 1].requestFocus();
      }
      return;
    }
    final wholeCode = value.length >= _controllers.length;
    // Typing over a filled box gives two digits; the new one is at the cursor.
    final typedOver = value.length == 2;
    if (typedOver) {
      final cursor = _controllers[index].selection.baseOffset;
      final digit = cursor == 1 ? value[0] : value[1];
      _setDigit(index, digit);
      if (index < _controllers.length - 1) {
        _focusNodes[index + 1].requestFocus();
      }
      return;
    }
    var box = wholeCode ? 0 : index;
    for (final digit in value.split('')) {
      if (box >= _controllers.length) break;
      _setDigit(box, digit);
      box++;
    }
    if (box >= _controllers.length) {
      _focusNodes[_controllers.length - 1].requestFocus();
    } else {
      _focusNodes[box].requestFocus();
    }
  }

  void _setDigit(int index, String digit) {
    _controllers[index].value = TextEditingValue(
      text: digit,
      selection: const TextSelection.collapsed(offset: 1),
    );
  }

  Future<void> _verify() async {
    final code = _controllers.map((controller) => controller.text).join();
    try {
      await _auth.verifyOtp(widget.email, code);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ApiErrorMessage.clean(
              error,
              fallback: _isBengali
                  ? 'OTP যাচাই করা যায়নি। আবার চেষ্টা করুন।'
                  : 'Could not verify OTP. Please try again.',
            ),
          ),
        ),
      );
      return;
    }
    if (!mounted) return;
    if (widget.registrationFlow) {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(
          builder: (_) => LoginScreen(
            initialRole: widget.initialRole,
            initialIdentifier: widget.email,
          ),
        ),
        (route) => false,
      );
      return;
    }
    late final Map<String, dynamic> user;
    try {
      user = await _auth.getMe();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ApiErrorMessage.clean(
              error,
              fallback: _isBengali
                  ? 'সেশন যাচাই করা যায়নি। আবার প্রবেশ করুন।'
                  : 'Could not verify your session. Please sign in again.',
            ),
          ),
        ),
      );
      return;
    }
    if (!mounted) return;
    final role = user['role'] is Map
        ? (user['role']['name']?.toString() ?? 'patient')
        : 'patient';
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(
        builder: (_) => MainNavigation(role: role),
      ),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: isDesktopWidth(context)
          ? null
          : AppBar(
              leading: const HealthBridgeBackButton(),
              title: Text(_isBengali ? 'OTP যাচাই' : 'Verify OTP'),
              actions: const [AppLocaleToggle()],
            ),
      body: AuthPageFrame(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LiquidWaveHeader(
                    borderRadius: 22,
                    padding: const EdgeInsets.all(18),
                    child: Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.20),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(
                            Icons.mark_email_read_outlined,
                            size: 26,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _text('OTP যাচাই', 'Verify OTP'),
                                style: theme.textTheme.titleMedium?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                widget.email,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: Colors.white.withValues(alpha: 0.88),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  GlassNotificationBanner(
                    tone: _sendError != null
                        ? GlassBannerTone.emergency
                        : GlassBannerTone.info,
                    message: _sendError ??
                        _text(
                          'ইমেইলে পাঠানো ৬ সংখ্যার OTP লিখুন',
                          'Enter the 6-digit code sent to your email',
                        ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                  ),
                  const SizedBox(height: 16),
                  GlassCard(
                    padding: const EdgeInsets.all(18),
                    borderRadius: 22,
                    child: Column(
                      children: [
                        TextButton(
                          onPressed:
                              _seconds == 0 && !_sending ? _send : null,
                          child: Text(
                            _seconds == 0
                                ? (_sending
                                    ? _text('OTP পাঠানো হচ্ছে…', 'Sending OTP…')
                                    : _text('OTP আবার পাঠান', 'Resend OTP'))
                                : _text(
                                    'আবার পাঠান: $_seconds সেকেন্ড',
                                    'Resend in $_seconds seconds',
                                  ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            for (var index = 0;
                                index < _controllers.length;
                                index++) ...[
                              SizedBox(
                                width: 42,
                                child: TextField(
                                  controller: _controllers[index],
                                  focusNode: _focusNodes[index],
                                  obscureText: false,
                                  textAlign: TextAlign.center,
                                  autofillHints: const [
                                    AutofillHints.oneTimeCode,
                                  ],
                                  keyboardType: TextInputType.number,
                                  inputFormatters: [
                                    const _AsciiDigits(),
                                    FilteringTextInputFormatter.digitsOnly,
                                  ],
                                  style: theme.textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: theme.brightness == Brightness.dark
                                        ? Colors.white
                                        : AppColors.primaryTealDark,
                                  ),
                                  // The theme's side padding would cut the digit.
                                  decoration: const InputDecoration(
                                    counterText: '',
                                    contentPadding:
                                        EdgeInsets.symmetric(vertical: 14),
                                  ),
                                  onChanged: (value) =>
                                      _onDigits(index, value),
                                ),
                              ),
                              if (index < 5) const SizedBox(width: 8),
                            ],
                          ],
                        ),
                        const SizedBox(height: 22),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: _verify,
                            child: Text(_text('যাচাই করুন', 'Verify')),
                          ),
                        ),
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
}

/// Accepts Bengali digits too, so a code copied from a Bengali message works.
class _AsciiDigits extends TextInputFormatter {
  const _AsciiDigits();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    const bengali = '০১২৩৪৫৬৭৮৯';
    final text = newValue.text.split('').map((character) {
      final digit = bengali.indexOf(character);
      return digit < 0 ? character : '$digit';
    }).join();
    return newValue.copyWith(text: text);
  }
}

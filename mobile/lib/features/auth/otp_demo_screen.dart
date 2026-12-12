import 'package:flutter/material.dart';
import 'dart:async';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../main.dart';
import '../../core/services/auth_service.dart';
import '../../shared/theme/app_colors.dart';

class OtpDemoScreen extends StatefulWidget {
  final String email;
  final AuthService? authService;

  const OtpDemoScreen({
    super.key,
    this.email = 'demo@healthbridge.local',
    this.authService,
  });

  @override
  State<OtpDemoScreen> createState() => _OtpDemoScreenState();
}

class _OtpDemoScreenState extends State<OtpDemoScreen> {
  final _controllers = List.generate(6, (_) => TextEditingController());
  final _focusNodes = List.generate(6, (_) => FocusNode());
  late final AuthService _auth = widget.authService ?? AuthService();
  String? _demoCode;
  String? _sendError;
  int _seconds = 30;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _send();
  }

  Future<void> _send() async {
    _timer?.cancel();
    setState(() {
      _demoCode = null;
      _sendError = null;
      _seconds = 0;
      for (final controller in _controllers) {
        controller.clear();
      }
    });
    try {
      final response = await _auth.sendDemoOtp(widget.email);
      final code = response['demo_code']?.toString();
      if (code == null || !RegExp(r'^\d{6}$').hasMatch(code)) {
        throw const FormatException('Invalid demo OTP response');
      }
      if (!mounted) return;
      setState(() {
        _demoCode = code;
        for (var index = 0; index < _controllers.length; index++) {
          _controllers[index].text = code[index];
        }
        _seconds = 30;
      });
      _timer?.cancel();
      _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!mounted) {
          timer.cancel();
          return;
        }
        if (_seconds <= 0) {
          timer.cancel();
          return;
        }
        setState(() => _seconds--);
      });
    } on Exception {
      if (!mounted) return;
      setState(() {
        _sendError = 'ডেমো OTP পাঠানো যায়নি';
        _seconds = 0;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ডেমো OTP পাঠানো যায়নি')),
      );
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    for (final controller in _controllers) {
      controller.dispose();
    }
    for (final node in _focusNodes) {
      node.dispose();
    }
    super.dispose();
  }

  Future<void> _verify() async {
    final code = _controllers.map((controller) => controller.text).join();
    late final Map<String, dynamic> user;
    try {
      user = await _auth.getMe();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('লগইন সেশন যাচাই করা যায়নি')),
      );
      return;
    }
    try {
      await _auth.verifyDemoOtp(widget.email, code);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ডেমো OTP সঠিক নয়')),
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
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar:
          AppBar(title: Text('OTP যাচাই', style: _bengaliStyle(fontSize: 18))),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const Icon(Icons.mark_email_read_outlined,
                  size: 56, color: AppColors.primary),
              const SizedBox(height: 20),
              Text(
                _sendError ??
                    (_demoCode == null
                        ? 'DEMO · OTP প্রস্তুত হচ্ছে'
                        : 'DEMO code: $_demoCode'),
                textAlign: TextAlign.center,
                style: _bengaliStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primaryDark,
                ),
              ),
              const SizedBox(height: 28),
              TextButton(
                onPressed: _seconds == 0 ? _send : null,
                child: Text(_seconds == 0
                    ? 'OTP আবার পাঠান'
                    : 'আবার পাঠান: $_seconds সেকেন্ড'),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var index = 0; index < _controllers.length; index++) ...[
                    SizedBox(
                      width: 42,
                      child: TextField(
                        controller: _controllers[index],
                        focusNode: _focusNodes[index],
                        textAlign: TextAlign.center,
                        maxLength: 1,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly
                        ],
                        style: _bengaliStyle(
                            fontSize: 20, fontWeight: FontWeight.w700),
                        decoration: const InputDecoration(counterText: ''),
                        onChanged: (value) {
                          if (value.isNotEmpty && index < 5) {
                            _focusNodes[index + 1].requestFocus();
                          }
                        },
                      ),
                    ),
                    if (index < 5) const SizedBox(width: 8),
                  ],
                ],
              ),
              const SizedBox(height: 28),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _verify,
                  child: Text(
                    'যাচাই করুন',
                    style: _bengaliStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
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
}

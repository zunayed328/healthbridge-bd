import 'package:flutter/material.dart';
import '../../shared/widgets/glass_components.dart';

import '../../core/services/auth_service.dart';
import '../../shared/localization/tr.dart';

class PasswordResetScreen extends StatefulWidget {
  final AuthService? authService;

  const PasswordResetScreen({super.key, this.authService});

  @override
  State<PasswordResetScreen> createState() => _PasswordResetScreenState();
}

class _PasswordResetScreenState extends State<PasswordResetScreen> {
  late final AuthService _auth = widget.authService ?? AuthService();
  final _email = TextEditingController();
  final _code = TextEditingController();
  final _password = TextEditingController();
  bool _sending = false;
  bool _resetting = false;
  bool _codeSent = false;

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _sendCode() async {
    setState(() => _sending = true);
    try {
      await _auth.requestPasswordReset(_email.text.trim());
      if (!mounted) return;
      setState(() => _codeSent = true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            tr('যদি অ্যাকাউন্টটি থাকে, ইমেইলে কোড পাঠানো হয়েছে',
                'If the account exists, a code was sent'),
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('কোড পাঠানো যায়নি', 'Could not send code'))),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _resetPassword() async {
    if (_password.text.length < 8) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(tr('পাসওয়ার্ড কমপক্ষে ৮ অক্ষরের হতে হবে',
              'Password must be at least 8 characters')),
        ),
      );
      return;
    }
    setState(() => _resetting = true);
    try {
      await _auth.resetPassword(
        email: _email.text.trim(),
        code: _code.text.trim(),
        newPassword: _password.text,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(tr('পাসওয়ার্ড পরিবর্তিত হয়েছে', 'Password reset')),
        ),
      );
      Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              tr('কোড বা পাসওয়ার্ড যাচাই করুন', 'Could not reset password')),
        ),
      );
    } finally {
      if (mounted) setState(() => _resetting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: const HealthBridgeBackButton(),
        title: Text(tr('পাসওয়ার্ড রিসেট', 'Reset password')),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            decoration: InputDecoration(labelText: tr('ইমেইল', 'Email')),
          ),
          const SizedBox(height: 12),
          ElevatedButton(
            onPressed: _sending ? null : _sendCode,
            child: _sending
                ? const CircularProgressIndicator()
                : Text(tr('ইমেইলে কোড পাঠান', 'Send code')),
          ),
          if (_codeSent) ...[
            const SizedBox(height: 24),
            TextField(
              controller: _code,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: tr('ইমেইল OTP', 'Email code'),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _password,
              obscureText: true,
              decoration: InputDecoration(
                labelText: tr('নতুন পাসওয়ার্ড', 'New password'),
              ),
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: _resetting ? null : _resetPassword,
              child: _resetting
                  ? const CircularProgressIndicator()
                  : Text(tr('পাসওয়ার্ড রিসেট করুন', 'Reset password')),
            ),
          ],
        ],
      ),
    );
  }
}

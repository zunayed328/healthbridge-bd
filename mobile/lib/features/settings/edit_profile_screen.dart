import 'package:flutter/material.dart';
import '../../core/services/demo_service.dart';
import '../../shared/theme/app_colors.dart';

class EditProfileScreen extends StatefulWidget {
  final DemoService? service;

  const EditProfileScreen({super.key, this.service});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  late final DemoService _service = widget.service ?? DemoService();
  final Map<String, TextEditingController> _controllers = {};
  bool _loading = true;
  bool _saving = false;
  bool _privacyAcknowledged = false;
  String? _error;

  static const _fields = {
    'name': 'নাম / Name',
    'dob': 'জন্মতারিখ / Date of birth',
    'gender': 'লিঙ্গ / Gender',
    'blood_group': 'রক্তের গ্রুপ / Blood group',
    'allergies': 'অ্যালার্জি / Allergies',
    'chronic_conditions': 'দীর্ঘমেয়াদি অবস্থা / Conditions',
    'emergency_contact': 'জরুরি যোগাযোগ / Emergency contact',
  };

  @override
  void initState() {
    super.initState();
    for (final key in _fields.keys) {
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
      final profile = await _service.getProfile();
      if (!mounted) return;
      for (final entry in profile.entries) {
        _controllers[entry.key]?.text = entry.value?.toString() ?? '';
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'প্রোফাইল লোড করা যায়নি');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    if (!_privacyAcknowledged || _saving) return;
    setState(() => _saving = true);
    try {
      await _service.updateProfile({
        for (final entry in _controllers.entries) entry.key: entry.value.text,
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('প্রোফাইল সংরক্ষিত · Profile saved')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('প্রোফাইল সংরক্ষণ করা যায়নি')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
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
    return Scaffold(
      appBar: AppBar(title: const Text('প্রোফাইল সম্পাদনা / Edit profile')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_error!),
                      TextButton(
                        onPressed: _load,
                        child: const Text('আবার চেষ্টা করুন'),
                      ),
                    ],
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    const Chip(label: Text('নমুনা ডেটা · Sample data')),
                    for (final entry in _controllers.entries)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: TextField(
                          controller: entry.value,
                          decoration: InputDecoration(
                            labelText: _fields[entry.key],
                          ),
                        ),
                      ),
                    const Card(
                      color: AppColors.warningLight,
                      child: ListTile(
                        leading:
                            Icon(Icons.lock_outline, color: AppColors.warning),
                        title: Text('গোপনীয়তা'),
                        subtitle: Text(
                          'এই সংবেদনশীল তথ্য আপনার অ্যাকাউন্টে সংরক্ষিত হবে। '
                          'শুধু প্রয়োজনীয় তথ্য দিন।',
                        ),
                      ),
                    ),
                    CheckboxListTile(
                      value: _privacyAcknowledged,
                      onChanged: (value) =>
                          setState(() => _privacyAcknowledged = value ?? false),
                      title: const Text('তথ্য সংরক্ষণে সম্মতি দিচ্ছি'),
                      controlAffinity: ListTileControlAffinity.leading,
                    ),
                    ElevatedButton(
                      onPressed:
                          _privacyAcknowledged && !_saving ? _save : null,
                      child: _saving
                          ? const CircularProgressIndicator()
                          : const Text('সংরক্ষণ করুন / Save'),
                    ),
                  ],
                ),
    );
  }
}

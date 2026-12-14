import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/demo_service.dart';
import '../../shared/theme/app_colors.dart';

class EditProfileScreen extends StatefulWidget {
  final DemoService? service;
  final AuthService? authService;

  const EditProfileScreen({super.key, this.service, this.authService});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  late final DemoService _service = widget.service ?? DemoService();
  late final AuthService _auth = widget.authService ?? AuthService();
  final ImagePicker _imagePicker = ImagePicker();
  final Map<String, TextEditingController> _controllers = {};
  Map<String, dynamic> _profile = {};
  bool _loading = true;
  bool _saving = false;
  bool _uploadingAvatar = false;
  bool _privacyAcknowledged = false;
  String? _error;

  static const _fields = {
    'full_name': 'নাম / Name',
    'phone': 'ফোন / Phone',
    'address': 'ঠিকানা / Address',
    'blood_group': 'রক্তের গ্রুপ / Blood group',
    'allergies': 'অ্যালার্জি / Allergies',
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
      final profile = widget.service == null
          ? await _auth.getMe()
          : await _service.getProfile();
      if (!mounted) return;
      _profile = profile;
      if (profile['full_name'] == null && profile['name'] != null) {
        profile['full_name'] = profile['name'];
      }
      if (profile['phone'] == null && profile['phone_number'] != null) {
        profile['phone'] = profile['phone_number'];
      }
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
      final payload = {
        for (final entry in _controllers.entries)
          entry.key:
              entry.value.text.trim().isEmpty ? null : entry.value.text.trim(),
      };
      final updated = widget.service == null
          ? await _auth.updateProfile(payload)
          : await _service.updateProfile({
              ...payload,
              'name': payload['full_name'],
            });
      if (!mounted) return;
      _profile = updated;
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

  Future<void> _pickAvatar() async {
    if (widget.service != null || _uploadingAvatar) return;
    final image = await _imagePicker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    if (image == null || !mounted) return;
    setState(() => _uploadingAvatar = true);
    try {
      _profile = await _auth.uploadAvatar(image);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ছবি আপলোড করা যায়নি · Upload failed')),
      );
    } finally {
      if (mounted) setState(() => _uploadingAvatar = false);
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
                    Center(
                      child: Stack(
                        alignment: Alignment.bottomRight,
                        children: [
                          CircleAvatar(
                            radius: 42,
                            backgroundColor: AppColors.primaryLight,
                            backgroundImage: AuthService.mediaUrl(
                                        _profile['avatar_url']?.toString()) ==
                                    null
                                ? null
                                : NetworkImage(
                                    AuthService.mediaUrl(
                                        _profile['avatar_url']?.toString())!,
                                  ),
                            child: _profile['avatar_url'] == null
                                ? const Icon(Icons.person_outline,
                                    size: 42, color: AppColors.primary)
                                : null,
                          ),
                          IconButton(
                            tooltip: 'Upload profile photo',
                            onPressed: _uploadingAvatar ? null : _pickAvatar,
                            icon: _uploadingAvatar
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2),
                                  )
                                : const Icon(Icons.camera_alt),
                            style: IconButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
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

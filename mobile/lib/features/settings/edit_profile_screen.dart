import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/demo_service.dart';
import '../../core/utils/api_error_message.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/widgets/glass_components.dart';
import '../../shared/widgets/responsive_layout.dart';
import '../../shared/localization/tr.dart';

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

  static Map<String, String> get _fields => {
    'full_name': tr('নাম', 'Name'),
    'phone': tr('ফোন', 'Phone'),
    'address': tr('ঠিকানা', 'Address'),
    'blood_group': tr('রক্তের গ্রুপ', 'Blood group'),
    'allergies': tr('অ্যালার্জি', 'Allergies'),
    'emergency_contact': tr('জরুরি যোগাযোগ', 'Emergency contact'),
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
      setState(() => _error = tr('প্রোফাইল লোড করা যায়নি', 'Could not load the profile'));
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
      final authPayload = Map<String, dynamic>.from(payload);
      authPayload['phone_number'] = authPayload.remove('phone');
      final updated = widget.service == null
          ? await _auth.updateProfile(authPayload)
          : await _service.updateProfile({
              ...payload,
              'name': payload['full_name'],
            });
      if (!mounted) return;
      setState(() => _profile = updated);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('প্রোফাইল সংরক্ষিত', 'Profile saved'))),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ApiErrorMessage.clean(
              error,
              fallback:
                  tr('প্রোফাইল সংরক্ষণ করা যায়নি', 'Could not save profile'),
            ),
          ),
        ),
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
      final updated = await _auth.uploadAvatar(image);
      if (!mounted) return;
      setState(() => _profile = updated);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('ছবি আপলোড হয়েছে', 'Photo updated'))),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('ছবি আপলোড করা যায়নি', 'Upload failed'))),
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
    final avatarUrl = AuthService.mediaUrl(_profile['avatar_url']?.toString());

    return Scaffold(
      appBar: AppBar(
        leading: const HealthBridgeBackButton(),
        title: Text(tr('প্রোফাইল সম্পাদনা', 'Edit profile')),
      ),
      body: ResponsivePageContainer(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(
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
                  )
                : ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      LiquidWaveHeader(
                        borderRadius: 22,
                        padding: const EdgeInsets.symmetric(vertical: 20),
                        child: Center(
                          child: Stack(
                            alignment: Alignment.bottomRight,
                            children: [
                              GlassAvatar(
                                imageUrl: avatarUrl,
                                radius: 44,
                              ),
                              IconButton(
                                tooltip: tr('প্রোফাইল ছবি আপলোড করুন', 'Upload profile photo'),
                                onPressed:
                                    _uploadingAvatar ? null : _pickAvatar,
                                icon: _uploadingAvatar
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(Icons.camera_alt_rounded),
                                style: IconButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  foregroundColor: AppColors.primaryTeal,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      GlassCard(
                        padding: const EdgeInsets.all(16),
                        borderRadius: 20,
                        child: Column(
                          children: [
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
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      GlassNotificationBanner.warning(
                        icon: Icons.lock_outline_rounded,
                        title: tr('গোপনীয়তা', 'Privacy'),
                        message:
                            tr('এই সংবেদনশীল তথ্য আপনার অ্যাকাউন্টে সংরক্ষিত হবে। শুধু প্রয়োজনীয় তথ্য দিন।', 'This sensitive information is saved in your account. Give only what is needed.'),
                      ),
                      CheckboxListTile(
                        activeColor: AppColors.primaryTeal,
                        value: _privacyAcknowledged,
                        onChanged: (value) => setState(
                          () => _privacyAcknowledged = value ?? false,
                        ),
                        title: Text(tr('তথ্য সংরক্ষণে সম্মতি দিচ্ছি', 'I agree to save this information')),
                        controlAffinity: ListTileControlAffinity.leading,
                      ),
                      ElevatedButton(
                        onPressed:
                            _privacyAcknowledged && !_saving ? _save : null,
                        child: _saving
                            ? const CircularProgressIndicator(
                                color: Colors.white,
                              )
                            : Text(tr('সংরক্ষণ করুন', 'Save')),
                      ),
                    ],
                  ),
      ),
    );
  }
}

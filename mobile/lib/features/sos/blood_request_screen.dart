import 'package:flutter/material.dart';
import '../../shared/widgets/glass_components.dart';
import '../../core/services/demo_service.dart';
import '../../shared/localization/app_locale_controller.dart';
import '../../shared/localization/app_strings.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/widgets/list_state.dart';

class BloodRequestScreen extends StatefulWidget {
  final DemoService? service;

  const BloodRequestScreen({super.key, this.service});

  @override
  State<BloodRequestScreen> createState() => _BloodRequestScreenState();
}

class _BloodRequestScreenState extends State<BloodRequestScreen> {
  late final DemoService _service = widget.service ?? DemoService();
  final _location = TextEditingController();
  final _requesterName = TextEditingController();
  final _requesterPhone = TextEditingController();
  final _hospital = TextEditingController();
  String _bloodGroup = 'A+';
  String _urgency = 'Normal';
  int _unitsNeeded = 1;
  List<Map<String, dynamic>> _requests = [];
  bool _loading = true;
  bool _loadingContact = true;
  bool _saving = false;
  String? _error;
  String? _contactError;

  @override
  void initState() {
    super.initState();
    _load();
    _loadContact();
  }

  Future<void> _loadContact() async {
    try {
      final contact = await _service.getBloodContact();
      if (!mounted) return;
      setState(() {
        _requesterName.text = contact['name']?.toString() ?? '';
        _requesterPhone.text = contact['phone']?.toString() ?? '';
        _loadingContact = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadingContact = false;
        _contactError = 'Profile contact unavailable; enter it below.';
      });
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final requests = await _service.getBlood();
      if (!mounted) return;
      setState(() => _requests = requests);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'রক্তের অনুরোধ লোড করা যায়নি');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _create() async {
    if (_location.text.trim().isEmpty ||
        _requesterName.text.trim().isEmpty ||
        _requesterPhone.text.trim().isEmpty ||
        _hospital.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            appLocaleController.languageCode == 'bn'
                ? 'নাম, ফোন, হাসপাতাল ও লোকেশন পূরণ করুন'
                : 'Enter a name, phone, hospital, and location.',
          ),
        ),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      await _service.createBlood(
        _bloodGroup,
        _location.text.trim(),
        _urgency,
        requesterName: _requesterName.text.trim(),
        requesterPhone: _requesterPhone.text.trim(),
        hospital: _hospital.text.trim(),
        unitsNeeded: _unitsNeeded,
      );
      if (!mounted) return;
      _location.clear();
      await _load();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            appLocaleController.languageCode == 'bn'
                ? 'অনুরোধ পাঠানো যায়নি'
                : 'Could not submit request.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _accept(Map<String, dynamic> request) async {
    try {
      await _service.acceptBlood(
        request['id'].toString(),
        donorName: _requesterName.text.trim(),
        donorPhone: _requesterPhone.text.trim(),
      );
      await _load();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            appLocaleController.languageCode == 'bn'
                ? 'দাতা হিসেবে গ্রহণ করা যায়নি'
                : 'Could not accept this request.',
          ),
        ),
      );
    }
  }

  Future<void> _fulfill(String requestId) async {
    try {
      await _service.fulfillBlood(requestId);
      await _load();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            appLocaleController.languageCode == 'bn'
                ? 'অনুরোধ পূরণ করা যায়নি'
                : 'Could not mark request fulfilled.',
          ),
        ),
      );
    }
  }

  @override
  void dispose() {
    _location.dispose();
    _requesterName.dispose();
    _requesterPhone.dispose();
    _hospital.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: const HealthBridgeBackButton(),
        title: Text(AppStrings.text(context, 'blood.title')),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Chip(label: Text('নমুনা ডেটা · Sample data')),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    AppStrings.text(context, 'blood.create'),
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _requesterName,
                    decoration: InputDecoration(
                      labelText:
                          AppStrings.text(context, 'blood.requester_name'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _requesterPhone,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(
                      labelText:
                          AppStrings.text(context, 'blood.requester_phone'),
                    ),
                  ),
                  if (_loadingContact)
                    const LinearProgressIndicator()
                  else if (_contactError != null)
                    Text(
                      _contactError!,
                      style: const TextStyle(color: AppColors.textSecondary),
                    ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _bloodGroup,
                    decoration: const InputDecoration(
                      labelText: 'রক্তের গ্রুপ / Blood group',
                    ),
                    items: ['A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-']
                        .map(
                          (value) => DropdownMenuItem(
                            value: value,
                            child: Text(value),
                          ),
                        )
                        .toList(),
                    onChanged: (value) =>
                        setState(() => _bloodGroup = value ?? 'A+'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _location,
                    decoration:
                        const InputDecoration(labelText: 'লোকেশন / Location'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _hospital,
                    decoration: InputDecoration(
                      labelText: AppStrings.text(context, 'blood.hospital'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<int>(
                    initialValue: _unitsNeeded,
                    decoration: InputDecoration(
                      labelText: AppStrings.text(context, 'blood.units'),
                    ),
                    items: [1, 2, 3, 4]
                        .map(
                          (value) => DropdownMenuItem(
                            value: value,
                            child: Text('$value'),
                          ),
                        )
                        .toList(),
                    onChanged: (value) =>
                        setState(() => _unitsNeeded = value ?? 1),
                  ),
                  const SizedBox(height: 8),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'Normal', label: Text('Normal')),
                      ButtonSegment(value: 'Urgent', label: Text('Urgent')),
                    ],
                    selected: {_urgency},
                    onSelectionChanged: (values) =>
                        setState(() => _urgency = values.first),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: _saving ? null : _create,
                    child: _saving
                        ? const CircularProgressIndicator()
                        : Text(AppStrings.text(context, 'blood.create')),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            AppStrings.text(context, 'blood.title'),
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          const Text(
            'Sample data donors · demo placeholders, no real contacts',
            style: TextStyle(color: AppColors.textSecondary),
          ),
          for (final sample in ['Sample data donor 1', 'Sample data donor 2'])
            Card(
              child: ListTile(
                leading: const Icon(Icons.person_outline),
                title: Text(sample),
                subtitle: const Text('Sample data · not a registered donor'),
              ),
            ),
          const SizedBox(height: 8),
          SizedBox(
            height: 320,
            child: ListStateView(
              loading: _loading,
              error: _error,
              isEmpty: !_loading && _error == null && _requests.isEmpty,
              onRetry: _load,
              emptyMessage: AppStrings.text(context, 'blood.none'),
              child: ListView.builder(
                itemCount: _requests.length,
                itemBuilder: (_, index) {
                  final request = _requests[index];
                  final details = <String>[
                    request['hospital']?.toString() ?? '',
                    request['location']?.toString() ?? '',
                    '${AppStrings.text(context, 'blood.units')}: '
                        '${request['units_needed'] ?? 1}',
                    request['status']?.toString() ?? '',
                    if (request['requester_phone'] != null)
                      '${AppStrings.text(context, 'blood.requester_phone')}: '
                          '${request['requester_phone']}',
                    if (request['donor_name'] != null)
                      '${request['donor_name']} · '
                          '${request['donor_phone'] ?? ''}',
                  ].where((line) => line.isNotEmpty).toList();
                  return Card(
                    child: ListTile(
                      leading: const CircleAvatar(
                        backgroundColor: AppColors.dangerLight,
                        child: Icon(Icons.bloodtype, color: AppColors.danger),
                      ),
                      title: Text(
                        '${request['blood_group']} · ${request['urgency']}',
                      ),
                      subtitle: Text(details.join('\n')),
                      isThreeLine: true,
                      trailing: request['can_accept'] == true
                          ? TextButton(
                              onPressed: () => _accept(request),
                              child: Text(
                                AppStrings.text(context, 'blood.donate'),
                              ),
                            )
                          : request['is_requester'] == true &&
                                  request['status'] == 'accepted'
                              ? TextButton(
                                  onPressed: () =>
                                      _fulfill(request['id'].toString()),
                                  child: Text(
                                    AppStrings.text(context, 'blood.fulfill'),
                                  ),
                                )
                              : null,
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

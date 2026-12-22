import 'package:flutter/material.dart';
import '../../shared/widgets/glass_components.dart';
import '../../core/services/demo_service.dart';
import '../../shared/localization/app_locale_controller.dart';
import '../../shared/localization/app_strings.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/widgets/list_state.dart';
import '../../shared/localization/tr.dart';
import '../../core/utils/api_error_message.dart';
import 'emergency_helpers.dart';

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
  bool _showMine = false;
  bool _showForm = false;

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
        _contactError = tr('প্রোফাইলে যোগাযোগের তথ্য নেই; নিচে লিখুন।',
            'Profile contact unavailable; enter it below.');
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
      setState(() => _error =
          tr('রক্তের অনুরোধ লোড করা যায়নি', 'Could not load blood requests'));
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
      setState(() {
        _showForm = false;
        _showMine = true;
      });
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
    final contact = await showDialog<(String, String)>(
      context: context,
      builder: (_) => _DonorDialog(
        name: _requesterName.text.trim(),
        phone: _requesterPhone.text.trim(),
      ),
    );
    if (contact == null || !mounted) return;
    try {
      await _service.acceptBlood(
        request['id'].toString(),
        donorName: contact.$1,
        donorPhone: contact.$2,
      );
      await _load();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ApiErrorMessage.clean(
              error,
              fallback: tr(
                'দাতা হিসেবে গ্রহণ করা যায়নি',
                'Could not accept this request.',
              ),
            ),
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
    int rank(Map<String, dynamic> request) => switch (request['status']) {
          'accepted' when request['is_donor'] == true => 0,
          'open' => request['matches_my_group'] == true ? 1 : 2,
          _ => 3,
        };
    final mine =
        _requests.where((item) => item['is_requester'] == true).toList();
    // First the one this user donates for, then open requests that match.
    final community = [
      for (final level in [0, 1, 2, 3])
        ..._requests.where(
          (item) => item['is_requester'] != true && rank(item) == level,
        ),
    ];
    final shown = _showMine ? mine : community;
    return Scaffold(
      appBar: AppBar(
        leading: const HealthBridgeBackButton(),
        title: Text(AppStrings.text(context, 'blood.title')),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ChoiceChip(
                key: const ValueKey('blood-community'),
                label: Text(
                  tr(
                    'সবার অনুরোধ (${community.length})',
                    'Community Requests (${community.length})',
                  ),
                ),
                selected: !_showMine,
                onSelected: (_) => setState(() => _showMine = false),
              ),
              ChoiceChip(
                key: const ValueKey('blood-mine'),
                label: Text(
                  tr(
                    'আমার অনুরোধ (${mine.length})',
                    'My Requests (${mine.length})',
                  ),
                ),
                selected: _showMine,
                onSelected: (_) => setState(() => _showMine = true),
              ),
              FilledButton.icon(
                key: const ValueKey('blood-new'),
                onPressed: () => setState(() => _showForm = !_showForm),
                icon: Icon(_showForm ? Icons.close : Icons.add, size: 18),
                label: Text(
                  _showForm
                      ? tr('বন্ধ করুন', 'Close')
                      : tr('রক্ত চাই', 'Request blood'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_showForm)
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
                        style: TextStyle(color: AppColors.mutedOn(context)),
                      ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: _bloodGroup,
                      decoration: InputDecoration(
                        labelText: tr('রক্তের গ্রুপ', 'Blood group'),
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
                          InputDecoration(labelText: tr('লোকেশন', 'Location')),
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
                      segments: [
                        ButtonSegment(
                            value: 'Normal',
                            label: Text(tr('সাধারণ', 'Normal'))),
                        ButtonSegment(
                            value: 'Urgent',
                            label: Text(tr('জরুরি', 'Urgent'))),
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
          if (!_showMine &&
              !_loading &&
              _error == null &&
              _service.myBloodGroup == null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                tr(
                  'প্রোফাইলে রক্তের গ্রুপ দিলে মিলে যাওয়া অনুরোধ আলাদা করে দেখানো হবে।',
                  'Add your blood group in your profile to highlight matching requests.',
                ),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          if (_loading || _error != null || shown.isEmpty)
            SizedBox(
              height: 260,
              child: ListStateView(
                loading: _loading,
                error: _error,
                isEmpty: true,
                onRetry: _load,
                emptyMessage: AppStrings.text(context, 'blood.none'),
              ),
            )
          else
            for (final request in shown) _requestCard(request),
        ],
      ),
    );
  }

  Widget _requestCard(Map<String, dynamic> request) {
    final theme = Theme.of(context);
    final matches = request['matches_my_group'] == true;
    final isMine = request['is_requester'] == true;
    final donorPhone = request['donor_phone']?.toString() ?? '';
    final phone = request['requester_phone']?.toString() ?? '';
    final name = writtenText(request['requester_name']);
    final lines = [
      [request['hospital'], request['location']]
          .map(writtenText)
          .where((part) => part.isNotEmpty)
          .join(' · '),
      tr(
        '${request['units_needed'] ?? 1} ব্যাগ দরকার',
        '${request['units_needed'] ?? 1} bag(s) needed',
      ),
      if (!isMine && name.isNotEmpty)
        tr('অনুরোধকারী: $name', 'Requested by: $name'),
      timeAgo(request['created_at']),
      if (request['is_donor'] == true)
        tr('আপনি দাতা হিসেবে সাড়া দিয়েছেন', 'You responded as the donor'),
      if (isMine && request['donor_name'] != null)
        tr(
          'দাতা: ${writtenText(request['donor_name'])}',
          'Donor: ${writtenText(request['donor_name'])}',
        ),
    ].where((line) => line.isNotEmpty);
    final actions = [
      if (request['can_accept'] == true)
        FilledButton.icon(
          onPressed: () => _accept(request),
          icon: const Icon(Icons.volunteer_activism, size: 18),
          label: Text(AppStrings.text(context, 'blood.donate')),
        ),
      if (isMine && donorPhone.isNotEmpty) CallButton(phone: donorPhone),
      if (!isMine && phone.isNotEmpty) CallButton(phone: phone),
      if (isMine && request['status'] == 'accepted')
        FilledButton(
          onPressed: () => _fulfill(request['id'].toString()),
          child: Text(AppStrings.text(context, 'blood.fulfill')),
        ),
    ];
    return Card(
      key: ValueKey('blood-${request['id']}'),
      shape: matches
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: AppColors.danger, width: 2),
            )
          : null,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: AppColors.dangerOn(context),
                  child: const Icon(Icons.bloodtype, color: AppColors.danger),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '${request['blood_group']} · ${statusText(request['urgency'])}',
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                bloodStatusPill(request['status']),
              ],
            ),
            if (matches)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  tr(
                    'আপনার রক্তের গ্রুপের সঙ্গে মিলেছে',
                    'Matches your blood group',
                  ),
                  style: TextStyle(
                    color: AppColors.accentOn(context),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            const SizedBox(height: 6),
            for (final line in lines) Text(line),
            if (actions.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(spacing: 8, runSpacing: 8, children: actions),
            ],
          ],
        ),
      ),
    );
  }
}

/// Asks before a donor's contact details go to the person who needs blood.
class _DonorDialog extends StatefulWidget {
  final String name;
  final String phone;

  const _DonorDialog({required this.name, required this.phone});

  @override
  State<_DonorDialog> createState() => _DonorDialogState();
}

class _DonorDialogState extends State<_DonorDialog> {
  late final _name = TextEditingController(text: widget.name);
  late final _phone = TextEditingController(text: widget.phone);

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ready = _name.text.trim().isNotEmpty && _phone.text.trim().isNotEmpty;
    return AlertDialog(
      title: Text(tr('রক্ত দেবেন?', 'Donate blood?')),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              tr(
                'অনুরোধকারী আপনার নাম ও ফোন দেখবেন, আপনি তার ফোন নম্বর পাবেন।',
                'The requester will see your name and phone, and you will get their phone number.',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _name,
              onChanged: (_) => setState(() {}),
              decoration:
                  InputDecoration(labelText: tr('আপনার নাম', 'Your name')),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              onChanged: (_) => setState(() {}),
              decoration:
                  InputDecoration(labelText: tr('আপনার ফোন', 'Your phone')),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(tr('বাতিল', 'Cancel')),
        ),
        FilledButton(
          key: const ValueKey('donor-confirm'),
          onPressed: ready
              ? () => Navigator.pop(
                    context,
                    (_name.text.trim(), _phone.text.trim()),
                  )
              : null,
          child: Text(tr('নিশ্চিত করুন', 'Confirm')),
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';
import '../../core/services/demo_service.dart';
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
  String _bloodGroup = 'A+';
  String _urgency = 'Normal';
  List<Map<String, dynamic>> _requests = [];
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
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
    if (_location.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('লোকেশন লিখুন / Enter a location')),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      await _service.createBlood(_bloodGroup, _location.text.trim(), _urgency);
      if (!mounted) return;
      _location.clear();
      await _load();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('অনুরোধ পাঠানো যায়নি / Request failed')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _location.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('রক্তের অনুরোধ')),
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
                  const Text('রক্তের অনুরোধ তৈরি করুন',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _bloodGroup,
                    decoration: const InputDecoration(
                        labelText: 'রক্তের গ্রুপ / Blood group'),
                    items: ['A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-']
                        .map((value) =>
                            DropdownMenuItem(value: value, child: Text(value)))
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
                        : const Text('অনুরোধ তৈরি করুন / Submit request'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text('অনুরোধের তালিকা / Request list',
              style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          SizedBox(
            height: 320,
            child: ListStateView(
              loading: _loading,
              error: _error,
              isEmpty: !_loading && _error == null && _requests.isEmpty,
              onRetry: _load,
              emptyMessage: 'কোনো অনুরোধ নেই / No requests',
              child: ListView.builder(
                itemCount: _requests.length,
                itemBuilder: (_, index) {
                  final request = _requests[index];
                  return Card(
                    child: ListTile(
                      leading: const CircleAvatar(
                        backgroundColor: AppColors.dangerLight,
                        child: Icon(Icons.bloodtype, color: AppColors.danger),
                      ),
                      title: Text(
                          '${request['blood_group']} · ${request['urgency']}'),
                      subtitle: Text(
                          '${request['location']}\nStatus: ${request['status']}'),
                      isThreeLine: true,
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

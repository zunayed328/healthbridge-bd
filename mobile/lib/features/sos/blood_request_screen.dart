import 'package:flutter/material.dart';
import '../../core/services/demo_service.dart';

class BloodRequestScreen extends StatefulWidget {
  const BloodRequestScreen({super.key});

  @override
  State<BloodRequestScreen> createState() => _BloodRequestScreenState();
}

class _BloodRequestScreenState extends State<BloodRequestScreen> {
  final _service = DemoService();
  final _location = TextEditingController();
  String _bloodGroup = 'A+';
  String _urgency = 'Normal';
  List<Map<String, dynamic>> _requests = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final requests = await _service.getBlood();
      if (!mounted) return;
      setState(() => _requests = requests);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _create() async {
    if (_location.text.trim().isEmpty) return;
    await _service.createBlood(_bloodGroup, _location.text.trim(), _urgency);
    _location.clear();
    await _load();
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
          const Text('নমুনা ডেটা · Sample data'),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            initialValue: _bloodGroup,
            items: ['A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-']
                .map((value) =>
                    DropdownMenuItem(value: value, child: Text(value)))
                .toList(),
            onChanged: (value) => setState(() => _bloodGroup = value ?? 'A+'),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _location,
            decoration: const InputDecoration(labelText: 'লোকেশন'),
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
              onPressed: _create, child: const Text('অনুরোধ তৈরি করুন')),
          const SizedBox(height: 16),
          if (_loading)
            const Center(child: CircularProgressIndicator())
          else
            for (final request in _requests)
              Card(
                child: ListTile(
                  title:
                      Text('${request['blood_group']} · ${request['urgency']}'),
                  subtitle: Text(
                      '${request['location']}\nStatus: ${request['status']}'),
                ),
              ),
        ],
      ),
    );
  }
}

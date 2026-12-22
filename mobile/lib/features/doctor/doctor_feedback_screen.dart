import 'package:flutter/material.dart';
import '../../shared/widgets/glass_components.dart';
import '../../core/services/demo_service.dart';
import '../../shared/localization/tr.dart';

class DoctorFeedbackScreen extends StatefulWidget {
  final String appointmentId;
  final DemoService? service;

  const DoctorFeedbackScreen({
    super.key,
    required this.appointmentId,
    this.service,
  });

  @override
  State<DoctorFeedbackScreen> createState() => _DoctorFeedbackScreenState();
}

class _DoctorFeedbackScreenState extends State<DoctorFeedbackScreen> {
  final _comment = TextEditingController();
  late final DemoService _service = widget.service ?? DemoService();
  int _rating = 5;
  bool _saving = false;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: const HealthBridgeBackButton(),
        title: Text(tr('ডাক্তারের মতামত', 'Rate the doctor')),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: List.generate(
                5,
                (index) => IconButton(
                  onPressed: () => setState(() => _rating = index + 1),
                  icon: Icon(
                    index < _rating ? Icons.star : Icons.star_border,
                    color: Colors.amber,
                  ),
                ),
              ),
            ),
            TextField(
              controller: _comment,
              maxLines: 4,
              decoration: InputDecoration(labelText: tr('মতামত', 'Feedback')),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _saving
                  ? null
                  : () async {
                      setState(() => _saving = true);
                      final navigator = Navigator.of(context);
                      final messenger = ScaffoldMessenger.of(context);
                      try {
                        await _service.createFeedback(
                            widget.appointmentId, _rating, _comment.text);
                        if (!mounted) return;
                        navigator.pop();
                      } catch (_) {
                        if (!mounted) return;
                        messenger.showSnackBar(
                          SnackBar(
                              content: Text(tr('মতামত সংরক্ষণ হয়নি',
                                  'Could not save the feedback'))),
                        );
                      } finally {
                        if (mounted) setState(() => _saving = false);
                      }
                    },
              child: Text(tr('সংরক্ষণ করুন', 'Save')),
            ),
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import '../../shared/theme/app_colors.dart';

class PrescriptionScanDemoScreen extends StatefulWidget {
  const PrescriptionScanDemoScreen({super.key});

  @override
  State<PrescriptionScanDemoScreen> createState() =>
      _PrescriptionScanDemoScreenState();
}

class _PrescriptionScanDemoScreenState
    extends State<PrescriptionScanDemoScreen> {
  final _textController = TextEditingController();
  final List<TextEditingController> _medicineControllers = [];
  final List<bool> _confirmed = [];
  bool _hasParsed = false;
  bool _usedList = false;

  @override
  void dispose() {
    _textController.dispose();
    for (final controller in _medicineControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  void _parseDemoText() {
    for (final controller in _medicineControllers) {
      controller.dispose();
    }
    _medicineControllers.clear();
    _confirmed.clear();
    final medicines = _textController.text
        .split(RegExp(r'[,;\n]'))
        .map((item) => item.trim())
        .map(
          (item) => item.replaceFirst(
            RegExp(r'^(medicine|medicines|ওষুধ)\s*:\s*', caseSensitive: false),
            '',
          ),
        )
        .where((item) => item.length >= 2)
        .toList();

    setState(() {
      for (final medicine in medicines) {
        _medicineControllers.add(TextEditingController(text: medicine));
        _confirmed.add(false);
      }
      _hasParsed = true;
      _usedList = false;
    });
  }

  bool get _allConfirmed =>
      _medicineControllers.isNotEmpty && _confirmed.every((value) => value);

  void _useList() {
    if (!_allConfirmed) return;
    setState(() => _usedList = true);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('তালিকা নিশ্চিত হয়েছে / List confirmed for demo use.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text(
          'প্রেসক্রিপশন স্ক্যান (ডেমো) / Prescription scan (demo)',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildBanner(),
            const SizedBox(height: 16),
            const Text(
              'নমুনা লেখা দিন / Enter sample text',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _textController,
              maxLines: 5,
              decoration: const InputDecoration(
                hintText: 'Medicine: Napa 500 mg, Seclo 20 mg',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: _parseDemoText,
              child: const Text('তালিকা তৈরি করুন / Parse demo text'),
            ),
            if (_hasParsed) ...[
              const SizedBox(height: 20),
              _buildDetectedList(),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildBanner() {
    return const Card(
      color: AppColors.warningLight,
      child: Padding(
        padding: EdgeInsets.all(14),
        child: Text(
          'শুধু ডেমো। সবসময় ডাক্তার বা ফার্মাসিস্টের পরামর্শ নিন।\n'
          'Demo only. Always check with a doctor or pharmacist.',
          style: TextStyle(color: AppColors.warning),
        ),
      ),
    );
  }

  Widget _buildDetectedList() {
    if (_medicineControllers.isEmpty) {
      return const Text(
        'কোনো ওষুধের লেখা পাওয়া যায়নি / No medicine-like text found.',
        textAlign: TextAlign.center,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'সনাক্ত করা লেখা / Detected text',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        ...List.generate(
          _medicineControllers.length,
          (index) => Card(
            child: CheckboxListTile(
              value: _confirmed[index],
              onChanged: (value) => setState(
                () => _confirmed[index] = value ?? false,
              ),
              title: TextField(
                controller: _medicineControllers[index],
                decoration: const InputDecoration(
                  labelText: 'ওষুধ / Medicine',
                  border: InputBorder.none,
                ),
                onChanged: (_) {
                  if (_confirmed[index]) {
                    setState(() => _confirmed[index] = false);
                  }
                },
              ),
              subtitle: const Text('আগে যাচাই করে টিক দিন / Check before confirming'),
              controlAffinity: ListTileControlAffinity.leading,
            ),
          ),
        ),
        const SizedBox(height: 8),
        ElevatedButton(
          onPressed: _allConfirmed ? _useList : null,
          child: Text(
            _usedList
                ? 'নিশ্চিত / Confirmed'
                : 'তালিকা ব্যবহার করুন / Use this list',
          ),
        ),
      ],
    );
  }
}

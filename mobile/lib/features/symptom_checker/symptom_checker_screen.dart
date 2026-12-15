import 'package:flutter/material.dart';
import '../../shared/widgets/glass_components.dart';
import '../../core/services/triage_service.dart';
import '../../shared/theme/app_colors.dart';

class SymptomCheckerScreen extends StatefulWidget {
  const SymptomCheckerScreen({super.key});

  @override
  State<SymptomCheckerScreen> createState() => _SymptomCheckerScreenState();
}

class _SymptomCheckerScreenState extends State<SymptomCheckerScreen> {
  final _symptomsController = TextEditingController();
  final _triageService = TriageService();
  TriageResult? _result;
  bool _isAnalyzing = false;
  String? _error;

  static const _quickSymptoms = [
    'জ্বর',
    'মাথা ব্যথা',
    'কাশি',
    'পেট ব্যথা',
    'বুকে ব্যথা',
    'শ্বাসকষ্ট',
    'বমি',
    'দুর্বলতা',
  ];

  @override
  void dispose() {
    _symptomsController.dispose();
    super.dispose();
  }

  Future<void> _analyzeSymptoms() async {
    final text = _symptomsController.text.trim();
    if (text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please describe your symptoms first.')),
      );
      return;
    }
    setState(() {
      _isAnalyzing = true;
      _error = null;
      _result = null;
    });
    try {
      final result = await _triageService.assess(text);
      if (mounted) setState(() => _result = result);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _isAnalyzing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: const HealthBridgeBackButton(),
        title: const Text('Symptom Checker',
            style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildDisclaimerCard(),
            const SizedBox(height: 16),
            _buildSymptomInput(),
            const SizedBox(height: 12),
            _buildQuickSymptoms(),
            const SizedBox(height: 16),
            _buildAnalyzeButton(),
            if (_isAnalyzing) ...[
              const SizedBox(height: 16),
              const Center(child: CircularProgressIndicator()),
            ],
            if (_error != null) ...[
              const SizedBox(height: 16),
              Text(_error!, style: const TextStyle(color: AppColors.danger)),
            ],
            if (_result != null) ...[
              const SizedBox(height: 16),
              _buildResultCard(_result!),
            ],
            const SizedBox(height: 16),
            _buildEmergencyCard(),
          ],
        ),
      ),
    );
  }

  Widget _buildDisclaimerCard() => const Card(
        color: AppColors.warningLight,
        child: Padding(
          padding: EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(Icons.info_outline, color: AppColors.warning),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'General triage guidance only — NOT a diagnosis. জরুরি লক্ষণ থাকলে এখনই চিকিৎসা নিন।',
                  style: TextStyle(fontSize: 12, color: Color(0xFFE65100)),
                ),
              ),
            ],
          ),
        ),
      );

  Widget _buildSymptomInput() => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('🩺 Describe Your Symptoms',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              const Text('আপনার সমস্যা বাংলায় বা ইংরেজিতে লিখুন',
                  style:
                      TextStyle(fontSize: 12, color: AppColors.textSecondary)),
              const SizedBox(height: 12),
              TextField(
                controller: _symptomsController,
                maxLines: 4,
                decoration: const InputDecoration(
                  hintText:
                      'Example: বুকে ব্যথা হচ্ছে, শ্বাস নিতে কষ্ট হচ্ছে...',
                ),
              ),
            ],
          ),
        ),
      );

  Widget _buildQuickSymptoms() => Wrap(
        spacing: 8,
        runSpacing: 6,
        children: _quickSymptoms.map((symptom) {
          return ActionChip(
            label: Text('+ $symptom'),
            onPressed: () {
              final current = _symptomsController.text;
              _symptomsController.text =
                  current.isEmpty ? symptom : '$current, $symptom';
            },
          );
        }).toList(),
      );

  Widget _buildAnalyzeButton() => SizedBox(
        width: double.infinity,
        height: 52,
        child: ElevatedButton.icon(
          onPressed: _isAnalyzing ? null : _analyzeSymptoms,
          icon: _isAnalyzing
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Colors.white))
              : const Icon(Icons.search),
          label: Text(_isAnalyzing ? 'Analyzing...' : 'Check Symptoms'),
        ),
      );

  Widget _buildResultCard(TriageResult result) {
    final emergency = result.triageCategory == 'emergency';
    final color = emergency ? AppColors.dangerDark : AppColors.primaryDark;
    return Card(
      color: emergency ? AppColors.dangerLight : Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(result.statusLabel,
                style: TextStyle(
                    fontSize: 18, fontWeight: FontWeight.bold, color: color)),
            const SizedBox(height: 12),
            _resultRow('ট্রায়াজ স্তর / Triage level',
                _triageLevel(result.triageCategory)),
            _resultRow('প্রস্তাবিত বিশেষজ্ঞ / Recommended specialty',
                result.recommendedSpecialty),
            if (result.redFlags.isNotEmpty)
              _resultRow(
                  'জরুরি সতর্কতা / Red flags', result.redFlags.join(', ')),
            _resultRow('পরবর্তী পদক্ষেপ / Action', result.action),
            const SizedBox(height: 8),
            Text(result.disclaimer,
                style: const TextStyle(
                    fontSize: 11, color: AppColors.textSecondary)),
          ],
        ),
      ),
    );
  }

  String _triageLevel(String category) {
    switch (category) {
      case 'emergency':
        return 'জরুরি / Emergency';
      case 'urgent':
      case 'routine':
        return 'ডাক্তার দেখান / See a doctor';
      case 'self_care':
        return 'নিজের যত্ন / Self-care';
      default:
        return 'ডাক্তার দেখান / See a doctor';
    }
  }

  Widget _resultRow(String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: RichText(
          text: TextSpan(
            style: const TextStyle(fontSize: 13, color: AppColors.textPrimary),
            children: [
              TextSpan(
                  text: '$label: ',
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              TextSpan(text: value),
            ],
          ),
        ),
      );

  Widget _buildEmergencyCard() => const Card(
        color: AppColors.dangerLight,
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text(
            '🚨 Emergency Signs — Call 999\nChest pain, breathing difficulty, unconsciousness, seizures, or severe bleeding require immediate care.',
            style: TextStyle(
                fontWeight: FontWeight.bold, color: AppColors.dangerDark),
          ),
        ),
      );
}

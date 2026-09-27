import 'package:flutter/material.dart';
import '../../shared/theme/app_colors.dart';

class SymptomCheckerScreen extends StatefulWidget {
  const SymptomCheckerScreen({super.key});

  @override
  State<SymptomCheckerScreen> createState() => _SymptomCheckerScreenState();
}

class _SymptomCheckerScreenState extends State<SymptomCheckerScreen> {
  final _symptomsController = TextEditingController();
  bool _isAnalyzing = false;
  bool _showComingSoon = false;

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

  void _analyzeSymptoms() {
    if (_symptomsController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please describe your symptoms first.')),
      );
      return;
    }
    setState(() {
      _isAnalyzing = true;
      _showComingSoon = false;
    });
    Future.delayed(const Duration(seconds: 2), () {
      if (!mounted) return;
      setState(() {
        _isAnalyzing = false;
        _showComingSoon = true;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text(
          'Symptom Checker',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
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
              _buildAnalyzingCard(),
            ],
            if (_showComingSoon) ...[
              const SizedBox(height: 16),
              _buildComingSoonCard(),
            ],
            const SizedBox(height: 16),
            _buildEmergencyCard(),
          ],
        ),
      ),
    );
  }

  Widget _buildDisclaimerCard() {
    return const Card(
      color: AppColors.warningLight,
      child: Padding(
        padding: EdgeInsets.all(14),
        child: Row(
          children: [
            Icon(Icons.info_outline, color: AppColors.warning),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'This tool provides general guidance only. It is NOT a diagnosis. Always consult a doctor for medical decisions.',
                style: TextStyle(fontSize: 12, color: Color(0xFFE65100)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSymptomInput() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '🩺 Describe Your Symptoms',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'আপনার সমস্যা বাংলায় বা ইংরেজিতে লিখুন',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _symptomsController,
              maxLines: 4,
              decoration: const InputDecoration(
                hintText: 'Example: বুকে ব্যথা হচ্ছে, শ্বাস নিতে কষ্ট হচ্ছে...',
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickSymptoms() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Quick Add:',
          style: TextStyle(
            fontWeight: FontWeight.w600,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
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
        ),
      ],
    );
  }

  Widget _buildAnalyzeButton() {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton.icon(
        onPressed: _isAnalyzing ? null : _analyzeSymptoms,
        icon: _isAnalyzing
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : const Icon(Icons.search),
        label: Text(_isAnalyzing ? 'Analyzing...' : 'Check Symptoms'),
      ),
    );
  }

  Widget _buildAnalyzingCard() {
    return const Card(
      child: Padding(
        padding: EdgeInsets.all(20),
        child: Column(
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 12),
            Text('Analyzing symptoms...'),
          ],
        ),
      ),
    );
  }

  Widget _buildComingSoonCard() {
    return const Card(
      color: AppColors.successLight,
      child: Padding(
        padding: EdgeInsets.all(20),
        child: Column(
          children: [
            Text(
              '🤖 AI Triage Engine',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xFF2E7D32),
              ),
            ),
            SizedBox(height: 12),
            Text(
              'The Bengali Federated Triage Classifier is currently in training. This feature will provide:',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: Color(0xFF388E3C)),
            ),
            SizedBox(height: 12),
            _FeatureRow(icon: '🚨', text: 'Emergency vs routine triage'),
            _FeatureRow(icon: '🏥', text: 'Specialist recommendation'),
            _FeatureRow(icon: '🔒', text: 'Privacy-preserving (federated)'),
            _FeatureRow(icon: '🇧🇩', text: 'Bengali language optimized'),
            SizedBox(height: 12),
            Text(
              'Coming soon — model training is in progress. Dataset: 70 labeled Bengali examples collected.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11,
                color: AppColors.textSecondary,
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmergencyCard() {
    return Card(
      color: AppColors.dangerLight,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '🚨 Emergency Signs — Call 999',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: AppColors.dangerDark,
              ),
            ),
            const SizedBox(height: 8),
            ...[
              'Chest pain or cannot breathe',
              'Loss of consciousness',
              'Severe bleeding that will not stop',
              'Stroke signs — face drooping, cannot speak',
              'Child not breathing or turning blue',
            ].map(
              (text) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Text(
                  '⚠ $text',
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.dangerDark,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.danger,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                '📞 Emergency: 999 | Ambulance: 199',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FeatureRow extends StatelessWidget {
  final String icon;
  final String text;

  const _FeatureRow({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Text(icon),
          const SizedBox(width: 8),
          Text(
            text,
            style: const TextStyle(color: Color(0xFF2E7D32)),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import '../../shared/widgets/glass_components.dart';
import '../../shared/widgets/responsive_layout.dart';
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
    'সর্দি-কাশি',
    'অ্যাসিডিটি',
    'মাথা ব্যথা',
    'পানিশূন্যতা',
    'বমি',
    'বুকে ব্যথা',
    'শ্বাসকষ্ট',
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
      appBar: AppBar(
        leading: const HealthBridgeBackButton(),
        title: const Text(
          'উপসর্গ যাচাই / Symptom Checker',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: ResponsivePageContainer(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const GlassNotificationBanner.warning(
                icon: Icons.info_outline_rounded,
                message:
                    'General triage guidance only — NOT a diagnosis. জরুরি লক্ষণ থাকলে এখনই চিকিৎসা নিন।',
              ),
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
                GlassNotificationBanner.emergency(message: _error!),
              ],
              if (_result != null) ...[
                const SizedBox(height: 16),
                _buildResultCard(_result!),
              ],
              const SizedBox(height: 16),
              const GlassNotificationBanner.emergency(
                title: 'Emergency Signs — Call 999',
                message:
                    'Chest pain, breathing difficulty, unconsciousness, seizures, or severe bleeding require immediate care.',
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSymptomInput() {
    final theme = Theme.of(context);
    return GlassCard(
      padding: const EdgeInsets.all(16),
      borderRadius: 20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'উপসর্গ লিখুন · Describe Your Symptoms',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'আপনার সমস্যা বাংলায় বা ইংরেজিতে লিখুন',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _symptomsController,
            maxLines: 4,
            decoration: const InputDecoration(
              hintText: 'Example: জ্বর ও গায়ে ব্যথা / Acidity and heartburn...',
            ),
          ),
        ],
      ),
    );
  }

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
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.search_rounded),
          label: Text(_isAnalyzing ? 'Analyzing...' : 'Check Symptoms'),
        ),
      );

  Widget _buildResultCard(TriageResult result) {
    final theme = Theme.of(context);
    final emergency = result.triageCategory == 'emergency';
    final color =
        emergency ? AppColors.emergencyCoralDark : AppColors.primaryTealDark;

    return GlassCard(
      padding: const EdgeInsets.all(16),
      borderRadius: 20,
      tintColor: emergency
          ? AppColors.emergencyCoralLight.withValues(alpha: 0.72)
          : null,
      borderColor: emergency
          ? AppColors.emergencyCoral.withValues(alpha: 0.45)
          : AppColors.primaryTeal.withValues(alpha: 0.25),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  result.statusLabel,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
              ),
              StatusPillBadge(
                label: _triageLevel(result.triageCategory),
                type: emergency
                    ? StatusPillType.emergency
                    : StatusPillType.verified,
                compact: true,
              ),
            ],
          ),
          const SizedBox(height: 12),
          _resultRow(
            'প্রস্তাবিত বিশেষজ্ঞ / Recommended specialty',
            result.recommendedSpecialty,
          ),
          if (result.redFlags.isNotEmpty)
            _resultRow('জরুরি সতর্কতা / Red flags', result.redFlags.join(', ')),
          _resultRow('পরবর্তী পদক্ষেপ / Action', result.action),
          if (result.homeCare.isNotEmpty) ...[
            const Divider(height: 20),
            Text(
              'প্রাথমিক চিকিৎসা ও করণীয় · Pre-doctor Home Care',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: AppColors.primaryTealDark,
              ),
            ),
            const SizedBox(height: 8),
            for (final step in result.homeCare)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.check_circle_outline_rounded,
                      size: 16,
                      color: AppColors.emeraldAccent,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(step, style: theme.textTheme.bodySmall),
                    ),
                  ],
                ),
              ),
          ],
          const SizedBox(height: 8),
          Text(
            result.disclaimer,
            style: theme.textTheme.labelSmall,
          ),
        ],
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
            style: Theme.of(context).textTheme.bodyMedium,
            children: [
              TextSpan(
                text: '$label: ',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              TextSpan(text: value),
            ],
          ),
        ),
      );
}

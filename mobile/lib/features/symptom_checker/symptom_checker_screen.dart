import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/utils/api_error_message.dart';
import '../../shared/widgets/glass_components.dart';
import '../../shared/widgets/responsive_layout.dart';
import '../../core/services/triage_service.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/localization/tr.dart';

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

  static List<String> get _quickSymptoms => [
        tr('জ্বর', 'Fever'),
        tr('সর্দি-কাশি', 'Cold and cough'),
        tr('অ্যাসিডিটি', 'Acidity'),
        tr('মাথা ব্যথা', 'Headache'),
        tr('পানিশূন্যতা', 'Dehydration'),
        tr('বমি', 'Vomiting'),
        tr('বুকে ব্যথা', 'Chest pain'),
        tr('শ্বাসকষ্ট', 'Breathing difficulty'),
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
        SnackBar(
            content: Text(tr('আগে আপনার উপসর্গ লিখুন।',
                'Please describe your symptoms first.'))),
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
      if (mounted) {
        setState(
          () => _error = ApiErrorMessage.clean(
            error,
            fallback: tr('এখন যাচাই করা যাচ্ছে না; জরুরি হলে ৯৯৯-এ কল করুন',
                'Check unavailable; call 999 in an emergency'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isAnalyzing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: const HealthBridgeBackButton(),
        title: Text(
          tr('উপসর্গ যাচাই', 'Symptom Checker'),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: ResponsivePageContainer(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GlassNotificationBanner.warning(
                icon: Icons.info_outline_rounded,
                message: tr(
                    'এটি শুধু প্রাথমিক নির্দেশনা, রোগ নির্ণয় নয়। জরুরি লক্ষণ থাকলে এখনই চিকিৎসা নিন।',
                    'General guidance only, not a diagnosis. If there are emergency signs, get care now.'),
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
              GlassNotificationBanner.emergency(
                title: tr('জরুরি লক্ষণ — ৯৯৯-এ কল করুন',
                    'Emergency Signs — Call 999'),
                message: tr(
                    'বুকে ব্যথা, শ্বাসকষ্ট, অজ্ঞান হওয়া, খিঁচুনি বা বেশি রক্তপাত হলে এখনই চিকিৎসা নিন।',
                    'Chest pain, breathing difficulty, unconsciousness, seizures, or severe bleeding require immediate care.'),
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
            tr('উপসর্গ লিখুন', 'Describe Your Symptoms'),
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            tr('আপনার সমস্যা বাংলায় বা ইংরেজিতে লিখুন',
                'Describe your problem in Bangla or English'),
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _symptomsController,
            maxLines: 4,
            decoration: InputDecoration(
              hintText: tr(
                  'যেমন: জ্বর ও গায়ে ব্যথা', 'Example: acidity and heartburn'),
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
          label: Text(_isAnalyzing
              ? tr('যাচাই হচ্ছে...', 'Analyzing...')
              : tr('উপসর্গ যাচাই করুন', 'Check Symptoms')),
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
          ? AppColors.dangerOn(context).withValues(alpha: 0.72)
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
                  serverText(result.statusLabel),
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
            tr('প্রস্তাবিত বিশেষজ্ঞ', 'Recommended specialty'),
            serverText(result.recommendedSpecialty),
          ),
          if (result.redFlags.isNotEmpty)
            _resultRow(tr('জরুরি সতর্কতা', 'Red flags'),
                result.redFlags.map(serverText).join(', ')),
          _resultRow(
              tr('পরবর্তী পদক্ষেপ', 'Action'), serverText(result.action)),
          if (emergency) ...[
            const SizedBox(height: 8),
            FilledButton.icon(
              key: const ValueKey('symptom-call-999'),
              onPressed: () => launchUrl(Uri(scheme: 'tel', path: '999')),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.emergencyCoral,
                foregroundColor: Colors.white,
              ),
              icon: const Icon(Icons.call_rounded),
              label: Text(tr('৯৯৯-এ কল করুন', 'Call 999')),
            ),
          ],
          if (result.homeCare.isNotEmpty) ...[
            const Divider(height: 20),
            Text(
              tr('প্রাথমিক চিকিৎসা ও করণীয়', 'Pre-doctor Home Care'),
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: AppColors.accentOn(context),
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
                      child: Text(serverText(step),
                          style: theme.textTheme.bodySmall),
                    ),
                  ],
                ),
              ),
          ],
          const SizedBox(height: 8),
          Text(
            serverText(result.disclaimer),
            style: theme.textTheme.labelSmall,
          ),
        ],
      ),
    );
  }

  String _triageLevel(String category) {
    switch (category) {
      case 'emergency':
        return tr('জরুরি', 'Emergency');
      case 'urgent':
      case 'routine':
        return tr('ডাক্তার দেখান', 'See a doctor');
      case 'self_care':
        return tr('নিজের যত্ন', 'Self-care');
      default:
        return tr('ডাক্তার দেখান', 'See a doctor');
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

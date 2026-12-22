import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../shared/theme/app_colors.dart';
import '../../shared/widgets/glass_components.dart';
import 'chat_entry.dart';
import '../../shared/localization/tr.dart' hide hasBengali;

Future<void> call999() => launchUrl(Uri(scheme: 'tel', path: '999'));

class UserBubble extends StatelessWidget {
  final ChatEntry entry;
  final VoidCallback? onRetry;

  const UserBubble({super.key, required this.entry, this.onRetry});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Align(
      alignment: Alignment.centerRight,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Container(
              margin: const EdgeInsets.symmetric(vertical: 5),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.primaryTeal, AppColors.primaryTealDark],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(18),
                  topRight: Radius.circular(18),
                  bottomLeft: Radius.circular(18),
                  bottomRight: Radius.circular(6),
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primaryTeal.withValues(alpha: 0.22),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Text(
                entry.message,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: Colors.white,
                ),
              ),
            ),
            if (entry.failed)
              TextButton.icon(
                onPressed: onRetry,
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.emergencyCoral,
                  visualDensity: VisualDensity.compact,
                ),
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: Text(tr('পাঠানো যায়নি · আবার চেষ্টা করুন',
                    'Not sent · Try again')),
              ),
          ],
        ),
      ),
    );
  }
}

class AssistantBubble extends StatelessWidget {
  final ChatEntry entry;

  const AssistantBubble({super.key, required this.entry});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: isDark ? Colors.white60 : AppColors.mutedOn(context),
    );
    return Align(
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 5),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isDark
                ? AppColors.darkSurface.withValues(alpha: 0.92)
                : Colors.white.withValues(alpha: 0.92),
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(18),
              topRight: Radius.circular(18),
              bottomRight: Radius.circular(18),
              bottomLeft: Radius.circular(6),
            ),
            border: Border.all(
              color: entry.emergency
                  ? AppColors.emergencyCoral.withValues(alpha: 0.45)
                  : (isDark ? AppColors.glassBorderDark : AppColors.border),
            ),
            boxShadow: [
              BoxShadow(
                color:
                    AppColors.slateInk.withValues(alpha: isDark ? 0.2 : 0.05),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (entry.emergency) ...[
                StatusPillBadge.emergency(
                  label: tr('জরুরি সতর্কতা', 'Urgent warning'),
                  compact: true,
                ),
                const SizedBox(height: 8),
              ],
              SelectableText(entry.message, style: theme.textTheme.bodyMedium),
              if (entry.emergency) ...[
                const SizedBox(height: 10),
                FilledButton.icon(
                  onPressed: call999,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.emergencyCoral,
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.call_rounded),
                  label: Text(tr('৯৯৯-এ কল করুন', 'Call 999')),
                ),
              ],
              for (final card in entry.cards)
                FirstAidCard(card: card, bengali: hasBengali(entry.message)),
              for (final medicine in entry.medicines)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    Icons.medication_outlined,
                    color: AppColors.accentOn(context),
                  ),
                  title: Text(
                    medicine['brand_name']?.toString() ?? '',
                    style: theme.textTheme.titleSmall,
                  ),
                  subtitle: Text(
                    medicine['generic_name']?.toString() ?? '',
                  ),
                ),
              for (final doctor in entry.doctors)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    Icons.person_outline_rounded,
                    color: AppColors.accentOn(context),
                  ),
                  title: Text(
                    serverText(doctor['specialty']),
                    style: theme.textTheme.titleSmall,
                  ),
                  subtitle: Text(
                    serverText(doctor['name']),
                  ),
                ),
              if (entry.source != null) ...[
                const SizedBox(height: 6),
                Text(
                  entry.source == 'ai'
                      ? tr('AI-এর লেখা, ভুল হতে পারে',
                          'Written by AI, may be wrong')
                      : tr('নির্ধারিত নিরাপত্তা নিয়মের উত্তর',
                          'Fixed safety text'),
                  style: muted,
                ),
              ],
              if (entry.disclaimer.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(serverText(entry.disclaimer), style: muted),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// First-aid steps, with a switch between Bangla and English.
class FirstAidCard extends StatefulWidget {
  final FirstAidCardData card;
  final bool bengali;

  const FirstAidCard({super.key, required this.card, required this.bengali});

  @override
  State<FirstAidCard> createState() => _FirstAidCardState();
}

class _FirstAidCardState extends State<FirstAidCard> {
  late bool _bengali = widget.bengali;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final card = widget.card;
    final color =
        card.emergency ? AppColors.emergencyCoral : AppColors.primaryTeal;
    final steps = _bengali ? card.stepsBn : card.stepsEn;
    final warning = _bengali ? card.warningBn : card.warningEn;
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.fromLTRB(12, 6, 6, 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.medical_services_outlined, size: 18, color: color),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _bengali ? card.titleBn : card.titleEn,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
                onPressed: () => setState(() => _bengali = !_bengali),
                child: Text(_bengali ? 'English' : 'বাংলা'),
              ),
            ],
          ),
          for (final (index, step) in steps.indexed)
            Padding(
              padding: const EdgeInsets.only(top: 6, right: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 20,
                    child: Text(
                      '${index + 1}.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: color,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(step, style: theme.textTheme.bodySmall),
                  ),
                ],
              ),
            ),
          if (warning != null)
            Padding(
              padding: const EdgeInsets.only(top: 8, right: 6),
              child: Text(
                warning,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppColors.emergencyCoralDark,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Three moving dots while the answer is being written.
class TypingBubble extends StatefulWidget {
  const TypingBubble({super.key});

  @override
  State<TypingBubble> createState() => _TypingBubbleState();
}

class _TypingBubbleState extends State<TypingBubble>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Semantics(
        label: tr('উত্তর লেখা হচ্ছে', 'Writing an answer'),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          child: AnimatedBuilder(
            animation: _controller,
            builder: (_, __) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var dot = 0; dot < 3; dot++)
                  Container(
                    width: 8,
                    height: 8,
                    margin: const EdgeInsets.only(right: 5),
                    decoration: BoxDecoration(
                      color: AppColors.primaryTeal.withValues(
                        alpha: (_controller.value * 3).floor() == dot ? 1 : 0.3,
                      ),
                      shape: BoxShape.circle,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

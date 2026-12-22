import 'package:flutter/material.dart';

import '../../shared/localization/tr.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/widgets/glass_components.dart';

enum DoctorReviewState { verified, pending, actionRequired }

DoctorReviewState doctorReviewState(Map<String, dynamic> profile) {
  if (profile['is_verified'] == true) return DoctorReviewState.verified;
  final number = profile['bmdc_registration_number'] ?? profile['bmdc_number'];
  final needsDetails = profile['needs_details'] == true ||
      (number?.toString().trim() ?? '').isEmpty;
  return needsDetails || profile['verification_status'] == 'rejected'
      ? DoctorReviewState.actionRequired
      : DoctorReviewState.pending;
}

/// Tells a doctor whether patients can find them, and what to do if not.
class DoctorVerificationBanner extends StatelessWidget {
  final Map<String, dynamic> profile;
  final VoidCallback? onEdit;

  const DoctorVerificationBanner({
    super.key,
    required this.profile,
    this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final state = doctorReviewState(profile);
    final rejected = profile['verification_status'] == 'rejected';
    final reviewMessage = serverText(profile['review_message']);
    final (color, icon, title, message, action) = switch (state) {
      DoctorReviewState.verified => (
          const Color(0xFF16A34A),
          Icons.verified_rounded,
          tr('যাচাইকৃত', 'Verified'),
          tr(
            'হেলথব্রিজ অ্যাডমিন আপনার প্রোফাইল অনুমোদন করেছেন। রোগীরা এখন আপনাকে খুঁজে বুক করতে পারবেন।',
            'A HealthBridge admin approved your profile. Patients can now find and book you.',
          ),
          tr('প্রোফাইল দেখুন', 'View profile'),
        ),
      DoctorReviewState.pending => (
          const Color(0xFFD97706),
          Icons.hourglass_top_rounded,
          tr('যাচাই অপেক্ষমাণ', 'Pending verification'),
          tr(
            'আপনার তথ্য অ্যাডমিন পর্যালোচনা করছেন। অনুমোদনের পর রোগীরা আপনাকে দেখতে পাবেন এবং আপনি প্রেসক্রিপশন দিতে পারবেন।',
            'An admin is reviewing your details. After approval patients can see you and you can issue prescriptions.',
          ),
          tr('তথ্য সম্পাদনা করুন', 'Edit details'),
        ),
      DoctorReviewState.actionRequired => (
          const Color(0xFFDC2626),
          Icons.error_outline_rounded,
          tr('আপনার কাজ বাকি', 'Action required'),
          rejected && reviewMessage.isNotEmpty
              ? reviewMessage
              : rejected
                  ? tr(
                      'অ্যাডমিন আপনার প্রোফাইল ফেরত দিয়েছেন। তথ্য ঠিক করে আবার জমা দিন।',
                      'An admin returned your profile. Correct your details and submit them again.',
                    )
                  : tr(
                      'অনুমোদন পেতে আপনার BMDC নম্বর, বিশেষত্ব, চেম্বার ও ফি জমা দিন।',
                      'To get approved, submit your BMDC number, specialty, chamber and fee.',
                    ),
          tr('BMDC ও প্রোফাইল জমা দিন', 'Submit BMDC and profile'),
        ),
    };
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return GlassCard(
      key: ValueKey('doctor-status-${state.name}'),
      padding: const EdgeInsets.all(16),
      borderRadius: 18,
      tintColor: Color.alphaBlend(
        color.withValues(alpha: isDark ? 0.18 : 0.08),
        isDark ? AppColors.darkSurface : Colors.white,
      ),
      borderColor: color.withValues(alpha: isDark ? 0.55 : 0.35),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, color: Colors.white, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: isDark ? Colors.white : AppColors.slateInk,
                  ),
                ),
                const SizedBox(height: 4),
                Text(message, style: theme.textTheme.bodyMedium),
                if (onEdit != null) ...[
                  const SizedBox(height: 10),
                  if (state == DoctorReviewState.actionRequired)
                    FilledButton.icon(
                      key: const ValueKey('doctor-status-action'),
                      style: FilledButton.styleFrom(
                        backgroundColor: color,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: onEdit,
                      icon: const Icon(Icons.badge_outlined, size: 18),
                      label: Text(action),
                    )
                  else
                    TextButton.icon(
                      key: const ValueKey('doctor-status-action'),
                      onPressed: onEdit,
                      icon: const Icon(Icons.badge_outlined, size: 18),
                      label: Text(action),
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

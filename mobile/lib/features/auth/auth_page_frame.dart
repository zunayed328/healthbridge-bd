import 'package:flutter/material.dart';

import '../../shared/localization/app_locale_controller.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/widgets/desktop_shell.dart';
import '../../shared/widgets/responsive_layout.dart';

String _text(String bn, String en) =>
    appLocaleController.languageCode == 'bn' ? bn : en;

/// The sign-in pages: unchanged on phones, and a split screen with the
/// project banner on the left on wide windows.
class AuthPageFrame extends StatelessWidget {
  final Widget child;

  const AuthPageFrame({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    if (!isDesktopWidth(context)) return ResponsivePageContainer(child: child);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      key: const ValueKey('auth-split-screen'),
      children: [
        const Expanded(flex: 11, child: _HeroBanner()),
        Expanded(
          flex: 10,
          child: ColoredBox(
            color: isDark ? AppColors.darkCanvas : AppColors.iceCanvas,
            child: SafeArea(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 24, 0),
                    child: Row(
                      children: [
                        if (Navigator.of(context).canPop())
                          IconButton(
                            tooltip: _text('ফিরে যান', 'Back'),
                            onPressed: () => Navigator.of(context).maybePop(),
                            icon: const Icon(Icons.arrow_back),
                          ),
                        const Spacer(),
                        const LanguageSwitch(),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 540),
                        child: child,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _HeroBanner extends StatelessWidget {
  const _HeroBanner();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final soft = Colors.white.withValues(alpha: 0.86);
    final metrics = [
      (
        Icons.medication_outlined,
        // The live catalogue holds 21,720 entries (checked 2026-12-22).
        '21,700+',
        _text('ওষুধের তথ্য', 'Medicines'),
      ),
      (
        Icons.groups_outlined,
        '4',
        _text('স্মার্ট ভূমিকা', 'Smart Roles'),
      ),
      (
        Icons.alt_route_rounded,
        'AI + OSRM',
        _text('চ্যাট ও রুট', 'AI Chat + OSRM Routing'),
      ),
    ];
    final features = [
      (
        Icons.forum_outlined,
        _text(
          'বাংলা ও ইংরেজিতে স্বাস্থ্য সহায়ক চ্যাট',
          'Health assistant chat in Bangla and English',
        ),
      ),
      (
        Icons.map_outlined,
        _text(
          'কাছের ফার্মেসির ম্যাপ ও রাস্তার পথ',
          'Map of nearby pharmacies with road routes',
        ),
      ),
      (
        Icons.description_outlined,
        _text(
          'ই-প্রেসক্রিপশন, অ্যাপয়েন্টমেন্ট ও ওষুধের রিমাইন্ডার',
          'E-prescriptions, appointments and medicine reminders',
        ),
      ),
    ];
    return DecoratedBox(
      key: const ValueKey('auth-hero-banner'),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.deepNavy, Color(0xFF0F5C73), AppColors.primaryTeal],
        ),
      ),
      child: Stack(
        children: [
          Positioned(right: -140, top: -120, child: _ring(420)),
          Positioned(left: -160, bottom: -200, child: _ring(480)),
          LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 620),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 40,
                        vertical: 32,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const HealthBridgeLogo(size: 56),
                              const SizedBox(width: 16),
                              Flexible(
                                child: Text(
                                  'HealthBridge BD',
                                  style: theme.headlineSmall?.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 32),
                          Text(
                            _text(
                              'আপনার স্বাস্থ্যসেবা, এক জায়গায়',
                              'Your healthcare, connected in one place',
                            ),
                            style: theme.displaySmall?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 38,
                              height: 1.3,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _text(
                              'রোগী, ডাক্তার, ফার্মেসি ও অ্যাডমিনের জন্য একটি বাংলা-প্রথম প্ল্যাটফর্ম।',
                              'A Bangla-first platform for patients, doctors, pharmacies and admins.',
                            ),
                            style: theme.bodyLarge?.copyWith(color: soft),
                          ),
                          const SizedBox(height: 28),
                          IntrinsicHeight(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                for (var i = 0; i < metrics.length; i++) ...[
                                  if (i > 0) const SizedBox(width: 12),
                                  Expanded(
                                    child: _MetricTile(
                                      icon: metrics[i].$1,
                                      value: metrics[i].$2,
                                      label: metrics[i].$3,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(height: 26),
                          for (final feature in features)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Row(
                                children: [
                                  Icon(
                                    feature.$1,
                                    size: 20,
                                    color: const Color(0xFF5EEAD4),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      feature.$2,
                                      style: theme.bodyMedium
                                          ?.copyWith(color: soft),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          const SizedBox(height: 14),
                          Text(
                            _text(
                              'এটি ডাক্তারের বিকল্প নয়; জরুরি অবস্থায় ৯৯৯ নম্বরে কল করুন।\n© ২০২৬ HealthBridge BD',
                              'Not a substitute for a doctor. In an emergency call 999.\n© 2026 HealthBridge BD',
                            ),
                            style: theme.bodySmall?.copyWith(color: soft),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _ring(double size) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.06),
            width: 56,
          ),
        ),
      );
}

class _MetricTile extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;

  const _MetricTile({
    required this.icon,
    required this.value,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: const Color(0xFF5EEAD4), size: 22),
          const SizedBox(height: 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: theme.titleLarge?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: theme.bodySmall?.copyWith(
              color: Colors.white.withValues(alpha: 0.88),
            ),
          ),
        ],
      ),
    );
  }
}

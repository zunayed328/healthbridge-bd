import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Responsive wrapper that gives mobile viewports (`<= 840px`) full-width
/// rendering while centering wide tablet/desktop/web viewports inside a
/// glass-framed container with soft medical gradient side margins.
class ResponsivePageContainer extends StatelessWidget {
  static const double desktopBreakpoint = 840;

  final Widget child;
  final double maxWidth;
  final EdgeInsetsGeometry? desktopMargin;
  final double borderRadius;

  const ResponsivePageContainer({
    super.key,
    required this.child,
    this.maxWidth = 1020,
    this.desktopMargin,
    this.borderRadius = 26,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;

        if (width <= desktopBreakpoint) {
          return child;
        }

        final outerGradient = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const [
                  AppColors.darkCanvas,
                  Color(0xFF0E1B2B),
                  Color(0xFF0C2229),
                ]
              : const [
                  AppColors.iceCanvas,
                  Color(0xFFEAF5F3),
                  Color(0xFFEBF7F2),
                ],
        );

        final frameColor = isDark
            ? AppColors.darkSurface.withValues(alpha: 0.78)
            : Colors.white.withValues(alpha: 0.76);

        final frameBorder = isDark
            ? AppColors.glassBorderDark
            : Colors.white.withValues(alpha: 0.55);

        return Container(
          width: double.infinity,
          decoration: BoxDecoration(gradient: outerGradient),
          child: Center(
            child: Padding(
              padding: desktopMargin ??
                  const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxWidth),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: frameColor,
                    borderRadius: BorderRadius.circular(borderRadius),
                    border: Border.all(color: frameBorder, width: 1.2),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.slateInk
                            .withValues(alpha: isDark ? 0.35 : 0.07),
                        blurRadius: 32,
                        offset: const Offset(0, 14),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(borderRadius),
                    child: child,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

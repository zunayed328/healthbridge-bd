import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import 'desktop_shell.dart';
import '../../shared/localization/tr.dart';

class HealthBridgeBackButton extends StatelessWidget {
  const HealthBridgeBackButton({super.key});

  @override
  Widget build(BuildContext context) {
    final inShell = DesktopShellScope.contains(context);
    // The sidebar replaces Back on the main pages of the desktop layout.
    if (inShell && (ModalRoute.of(context)?.isFirst ?? false)) {
      return const SizedBox.shrink();
    }
    return IconButton(
      tooltip: tr('ফিরে যান', 'Back'),
      icon: const Icon(Icons.arrow_back),
      onPressed: () {
        final navigator = Navigator.of(context, rootNavigator: !inShell);
        if (navigator.canPop()) {
          navigator.pop();
        } else {
          navigator.pushNamedAndRemoveUntil('/home', (_) => false);
        }
      },
    );
  }
}

class GlassCard extends StatefulWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final double borderRadius;
  final Color? tintColor;
  final Color? borderColor;
  final Gradient? gradient;
  final List<BoxShadow>? shadows;
  final double? width;
  final double? height;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool enablePressAnimation;
  final double pressScale;

  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin,
    this.borderRadius = 20,
    this.tintColor,
    this.borderColor,
    this.gradient,
    this.shadows,
    this.width,
    this.height,
    this.onTap,
    this.onLongPress,
    this.enablePressAnimation = true,
    this.pressScale = 0.975,
  });

  @override
  State<GlassCard> createState() => _GlassCardState();
}

class _GlassCardState extends State<GlassCard> {
  bool _isPressed = false;

  bool get _isInteractive => widget.onTap != null || widget.onLongPress != null;

  void _setPressed(bool pressed) {
    if (!widget.enablePressAnimation || !_isInteractive) return;
    if (_isPressed == pressed) return;
    setState(() => _isPressed = pressed);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final radius = BorderRadius.circular(widget.borderRadius);
    final resolvedTint = widget.tintColor ??
        (isDark
            ? AppColors.glassDark
            : Colors.white.withValues(alpha: 0.72));
    final resolvedBorder = widget.borderColor ??
        (isDark
            ? AppColors.glassBorderDark
            : Colors.white.withValues(alpha: 0.35));
    final resolvedShadows = widget.shadows ??
        [
          BoxShadow(
            color: AppColors.slateInk.withValues(alpha: isDark ? 0.28 : 0.06),
            blurRadius: 16,
            spreadRadius: 0,
            offset: const Offset(0, 6),
          ),
          BoxShadow(
            color: AppColors.primaryTeal.withValues(alpha: isDark ? 0.08 : 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ];

    Widget content = Padding(
      padding: widget.padding,
      child: widget.child,
    );

    if (_isInteractive) {
      content = InkWell(
        borderRadius: radius,
        onTap: widget.onTap,
        onLongPress: widget.onLongPress,
        onHighlightChanged: _setPressed,
        splashColor: AppColors.primaryTeal.withValues(alpha: 0.08),
        highlightColor: AppColors.primaryTeal.withValues(alpha: 0.04),
        child: content,
      );
    }

    content = Material(
      type: MaterialType.transparency,
      child: content,
    );

    final card = Container(
      width: widget.width,
      height: widget.height,
      margin: widget.margin,
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: resolvedShadows,
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: widget.gradient == null ? resolvedTint : null,
            gradient: widget.gradient,
            borderRadius: radius,
            border: Border.all(
              color: resolvedBorder,
              width: 1,
            ),
          ),
          child: content,
        ),
      ),
    );

    if (!widget.enablePressAnimation || !_isInteractive) {
      return card;
    }

    return AnimatedScale(
      scale: _isPressed ? widget.pressScale : 1.0,
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOutBack,
      child: card,
    );
  }
}

/// Lightweight, 60fps-friendly fluid water-wave gradient backdrop for hero
/// health cards and dashboard headers.
class LiquidWaveHeader extends StatefulWidget {
  final Widget child;
  final double? height;
  final double borderRadius;
  final EdgeInsetsGeometry padding;
  final List<Color>? colors;
  final Duration duration;
  final bool animate;

  const LiquidWaveHeader({
    super.key,
    required this.child,
    this.height,
    this.borderRadius = 24,
    this.padding = const EdgeInsets.all(20),
    this.colors,
    this.duration = const Duration(seconds: 7),
    this.animate = true,
  });

  @override
  State<LiquidWaveHeader> createState() => _LiquidWaveHeaderState();
}

class _LiquidWaveHeaderState extends State<LiquidWaveHeader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant LiquidWaveHeader oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) {
      _controller.duration = widget.duration;
    }
    if (oldWidget.animate != widget.animate) {
      _syncAnimation();
    }
  }

  bool get _isWidgetTest => WidgetsBinding.instance.runtimeType
      .toString()
      .contains('TestWidgetsFlutterBinding');

  void _syncAnimation() {
    final animationsDisabled =
        (MediaQuery.maybeDisableAnimationsOf(context) ?? false) ||
            _isWidgetTest;
    if (widget.animate && !animationsDisabled) {
      if (!_controller.isAnimating) {
        _controller.repeat();
      }
    } else {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(widget.borderRadius);
    final palette = widget.colors ??
        const [
          AppColors.primaryTealDark,
          AppColors.primaryTeal,
          AppColors.emeraldAccent,
        ];

    return Container(
      height: widget.height,
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryTeal.withValues(alpha: 0.22),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Stack(
          children: [
            Positioned.fill(
              child: RepaintBoundary(
                child: AnimatedBuilder(
                  animation: _controller,
                  builder: (context, _) => CustomPaint(
                    painter: _LiquidWavePainter(
                      phase: _controller.value * math.pi * 2,
                      colors: palette,
                    ),
                    isComplex: true,
                    willChange: widget.animate,
                  ),
                ),
              ),
            ),
            Padding(
              padding: widget.padding,
              child: widget.child,
            ),
          ],
        ),
      ),
    );
  }
}

class _LiquidWavePainter extends CustomPainter {
  final double phase;
  final List<Color> colors;

  const _LiquidWavePainter({
    required this.phase,
    required this.colors,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final backgroundPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: colors,
      ).createShader(rect);
    canvas.drawRect(rect, backgroundPaint);

    // Subtle specular radial glow in top-right corner
    final glowPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(0.75, -0.7),
        radius: 1.0,
        colors: [
          Colors.white.withValues(alpha: 0.20),
          Colors.white.withValues(alpha: 0.0),
        ],
      ).createShader(rect);
    canvas.drawRect(rect, glowPaint);

    _drawWave(
      canvas: canvas,
      size: size,
      baselineRatio: 0.68,
      amplitude: 10,
      frequency: 1.35,
      phaseShift: phase,
      color: Colors.white.withValues(alpha: 0.10),
    );
    _drawWave(
      canvas: canvas,
      size: size,
      baselineRatio: 0.80,
      amplitude: 8,
      frequency: 1.85,
      phaseShift: -phase + 1.4,
      color: AppColors.emeraldSoft.withValues(alpha: 0.16),
    );
  }

  void _drawWave({
    required Canvas canvas,
    required Size size,
    required double baselineRatio,
    required double amplitude,
    required double frequency,
    required double phaseShift,
    required Color color,
  }) {
    if (size.width <= 0 || size.height <= 0) return;

    final path = Path();
    final baselineY = size.height * baselineRatio;
    final step = (size.width / 24).clamp(6.0, 18.0);

    path.moveTo(0, size.height);
    for (double x = 0; x <= size.width; x += step) {
      final normalized = x / size.width;
      final y = baselineY +
          math.sin((normalized * math.pi * 2 * frequency) + phaseShift) *
              amplitude;
      path.lineTo(x, y);
    }
    final endY = baselineY +
        math.sin((math.pi * 2 * frequency) + phaseShift) * amplitude;
    path.lineTo(size.width, endY);
    path.lineTo(size.width, size.height);
    path.close();

    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _LiquidWavePainter oldDelegate) {
    return oldDelegate.phase != phase || oldDelegate.colors != colors;
  }
}

/// Semantic tone for [GlassNotificationBanner].
enum GlassBannerTone { info, success, warning, emergency }

/// iOS notification-style translucent alert banner for bilingual status,
/// clinical notices, and emergency prompts.
class GlassNotificationBanner extends StatelessWidget {
  final String? title;
  final String message;
  final GlassBannerTone tone;
  final IconData? icon;
  final String? actionLabel;
  final VoidCallback? onAction;
  final VoidCallback? onDismiss;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry? margin;
  final EdgeInsetsGeometry padding;
  final double borderRadius;

  const GlassNotificationBanner({
    super.key,
    this.title,
    required this.message,
    this.tone = GlassBannerTone.info,
    this.icon,
    this.actionLabel,
    this.onAction,
    this.onDismiss,
    this.onTap,
    this.margin,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    this.borderRadius = 18,
  });

  const GlassNotificationBanner.info({
    super.key,
    this.title,
    required this.message,
    this.icon,
    this.actionLabel,
    this.onAction,
    this.onDismiss,
    this.onTap,
    this.margin,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    this.borderRadius = 18,
  }) : tone = GlassBannerTone.info;

  const GlassNotificationBanner.success({
    super.key,
    this.title,
    required this.message,
    this.icon,
    this.actionLabel,
    this.onAction,
    this.onDismiss,
    this.onTap,
    this.margin,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    this.borderRadius = 18,
  }) : tone = GlassBannerTone.success;

  const GlassNotificationBanner.warning({
    super.key,
    this.title,
    required this.message,
    this.icon,
    this.actionLabel,
    this.onAction,
    this.onDismiss,
    this.onTap,
    this.margin,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    this.borderRadius = 18,
  }) : tone = GlassBannerTone.warning;

  const GlassNotificationBanner.emergency({
    super.key,
    this.title,
    required this.message,
    this.icon,
    this.actionLabel,
    this.onAction,
    this.onDismiss,
    this.onTap,
    this.margin,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    this.borderRadius = 18,
  }) : tone = GlassBannerTone.emergency;

  ({Color accent, Color tint, IconData icon}) _palette(bool isDark) {
    switch (tone) {
      case GlassBannerTone.success:
        return (
          accent: AppColors.emeraldAccent,
          tint: AppColors.emeraldAccent.withValues(alpha: isDark ? 0.16 : 0.10),
          icon: Icons.check_circle_outline_rounded,
        );
      case GlassBannerTone.warning:
        return (
          accent: AppColors.amberWarm,
          tint: AppColors.amberWarm.withValues(alpha: isDark ? 0.16 : 0.12),
          icon: Icons.warning_amber_rounded,
        );
      case GlassBannerTone.emergency:
        return (
          accent: AppColors.emergencyCoral,
          tint: AppColors.emergencyCoral.withValues(alpha: isDark ? 0.18 : 0.11),
          icon: Icons.emergency_outlined,
        );
      case GlassBannerTone.info:
        return (
          accent: isDark ? const Color(0xFF2DD4BF) : AppColors.primaryTeal,
          tint: AppColors.primaryTeal.withValues(alpha: isDark ? 0.18 : 0.09),
          icon: Icons.notifications_active_outlined,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final palette = _palette(isDark);
    final baseGlass = isDark
        ? AppColors.darkSurface.withValues(alpha: 0.78)
        : Colors.white.withValues(alpha: 0.78);
    final effectiveFill = Color.alphaBlend(palette.tint, baseGlass);

    return GlassCard(
      margin: margin,
      padding: padding,
      borderRadius: borderRadius,
      tintColor: effectiveFill,
      borderColor: isDark
          ? palette.accent.withValues(alpha: 0.32)
          : Colors.white.withValues(alpha: 0.45),
      onTap: onTap,
      enablePressAnimation: onTap != null,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: palette.accent.withValues(alpha: isDark ? 0.24 : 0.14),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(
              icon ?? palette.icon,
              size: 20,
              color: palette.accent,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (title != null && title!.trim().isNotEmpty) ...[
                  Text(
                    title!,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      height: 1.38,
                    ),
                  ),
                  const SizedBox(height: 2),
                ],
                Text(
                  message,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: isDark ? Colors.white.withValues(alpha: 0.90) : AppColors.slateInk,
                    height: 1.42,
                  ),
                ),
                if (actionLabel != null && onAction != null) ...[
                  const SizedBox(height: 6),
                  TextButton(
                    onPressed: onAction,
                    style: TextButton.styleFrom(
                      foregroundColor: palette.accent,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(actionLabel!),
                  ),
                ],
              ],
            ),
          ),
          if (onDismiss != null)
            IconButton(
              onPressed: onDismiss,
              icon: const Icon(Icons.close_rounded, size: 18),
              color: isDark ? Colors.white70 : AppColors.slateMuted,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              tooltip: tr('বন্ধ করুন', 'Dismiss'),
            ),
        ],
      ),
    );
  }
}

/// Visual presets for [StatusPillBadge].
enum StatusPillType {
  inStock,
  lowStock,
  outOfStock,
  verified,
  delivered,
  pending,
  emergency,
  neutral,
}

/// Soft-tinted iOS-style status pill badge (`In Stock`, `Verified`, `Delivered`,
/// `Pending`, and emergency/neutral variants).
class StatusPillBadge extends StatelessWidget {
  final String label;
  final StatusPillType type;
  final IconData? icon;
  final bool showDot;
  final bool compact;
  final Color? foregroundColor;
  final Color? backgroundColor;
  final Color? borderColor;

  const StatusPillBadge({
    super.key,
    required this.label,
    this.type = StatusPillType.neutral,
    this.icon,
    this.showDot = true,
    this.compact = false,
    this.foregroundColor,
    this.backgroundColor,
    this.borderColor,
  });

  const StatusPillBadge.inStock({
    super.key,
    this.label = 'In Stock',
    this.icon,
    this.showDot = true,
    this.compact = false,
    this.foregroundColor,
    this.backgroundColor,
    this.borderColor,
  }) : type = StatusPillType.inStock;

  const StatusPillBadge.lowStock({
    super.key,
    this.label = 'Low Stock',
    this.icon,
    this.showDot = true,
    this.compact = false,
    this.foregroundColor,
    this.backgroundColor,
    this.borderColor,
  }) : type = StatusPillType.lowStock;

  const StatusPillBadge.outOfStock({
    super.key,
    this.label = 'Out of Stock',
    this.icon,
    this.showDot = true,
    this.compact = false,
    this.foregroundColor,
    this.backgroundColor,
    this.borderColor,
  }) : type = StatusPillType.outOfStock;

  const StatusPillBadge.verified({
    super.key,
    this.label = 'Verified',
    this.icon = Icons.verified_rounded,
    this.showDot = false,
    this.compact = false,
    this.foregroundColor,
    this.backgroundColor,
    this.borderColor,
  }) : type = StatusPillType.verified;

  const StatusPillBadge.delivered({
    super.key,
    this.label = 'Delivered',
    this.icon = Icons.check_circle_rounded,
    this.showDot = false,
    this.compact = false,
    this.foregroundColor,
    this.backgroundColor,
    this.borderColor,
  }) : type = StatusPillType.delivered;

  const StatusPillBadge.pending({
    super.key,
    this.label = 'Pending',
    this.icon,
    this.showDot = true,
    this.compact = false,
    this.foregroundColor,
    this.backgroundColor,
    this.borderColor,
  }) : type = StatusPillType.pending;

  const StatusPillBadge.emergency({
    super.key,
    this.label = 'Emergency',
    this.icon = Icons.priority_high_rounded,
    this.showDot = false,
    this.compact = false,
    this.foregroundColor,
    this.backgroundColor,
    this.borderColor,
  }) : type = StatusPillType.emergency;

  /// Maps raw status strings (English or Bangla) into the matching pill style.
  factory StatusPillBadge.fromStatus(
    String status, {
    Key? key,
    String? label,
    bool compact = false,
  }) {
    // Screens may pass the code or the word shown in either language.
    final normalized = status.trim().toLowerCase();
    final resolvedType = switch (normalized) {
      'in_stock' || 'in stock' || 'available' || 'মজুদ আছে' || 'মজুত আছে' =>
        StatusPillType.inStock,
      'low_stock' || 'low stock' || 'কম মজুত' => StatusPillType.lowStock,
      'verified' || 'approved' || 'যাচাইকৃত' => StatusPillType.verified,
      'delivered' || 'completed' || 'paid' || 'ডেলিভারড' || 'সম্পন্ন' =>
        StatusPillType.delivered,
      'pending' || 'placed' || 'processing' || 'waiting' || 'অপেক্ষমাণ' =>
        StatusPillType.pending,
      'out_of_stock' || 'out of stock' || 'স্টক শেষ' || 'মজুত নেই' =>
        StatusPillType.outOfStock,
      'emergency' || 'critical' || 'cancelled' || 'জরুরি' =>
        StatusPillType.emergency,
      _ => StatusPillType.neutral,
    };
    return StatusPillBadge(
      key: key,
      label: label ?? status,
      type: resolvedType,
      compact: compact,
    );
  }

  ({Color fg, Color bg, Color border}) _colors(bool isDark) {
    switch (type) {
      case StatusPillType.inStock:
      case StatusPillType.delivered:
        return (
          fg: isDark ? const Color(0xFF34D399) : AppColors.primaryTealDark,
          bg: AppColors.emeraldAccent.withValues(alpha: isDark ? 0.18 : 0.13),
          border: AppColors.emeraldAccent.withValues(alpha: isDark ? 0.35 : 0.28),
        );
      case StatusPillType.verified:
        return (
          fg: isDark ? const Color(0xFF2DD4BF) : AppColors.primaryTeal,
          bg: AppColors.primaryTeal.withValues(alpha: isDark ? 0.20 : 0.12),
          border: AppColors.primaryTeal.withValues(alpha: isDark ? 0.36 : 0.26),
        );
      case StatusPillType.pending:
      case StatusPillType.lowStock:
        return (
          fg: isDark ? const Color(0xFFFCD34D) : AppColors.amberWarmDark,
          bg: AppColors.amberWarm.withValues(alpha: isDark ? 0.18 : 0.14),
          border: AppColors.amberWarm.withValues(alpha: isDark ? 0.36 : 0.30),
        );
      case StatusPillType.emergency:
      case StatusPillType.outOfStock:
        return (
          fg: isDark ? const Color(0xFFFCA5A5) : AppColors.emergencyCoralDark,
          bg: AppColors.emergencyCoral.withValues(alpha: isDark ? 0.20 : 0.12),
          border: AppColors.emergencyCoral.withValues(alpha: isDark ? 0.38 : 0.28),
        );
      case StatusPillType.neutral:
        return (
          fg: isDark ? Colors.white70 : AppColors.slateMuted,
          bg: AppColors.slateSubtle.withValues(alpha: isDark ? 0.18 : 0.14),
          border: AppColors.slateSubtle.withValues(alpha: isDark ? 0.30 : 0.26),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final defaults = _colors(isDark);
    final fg = foregroundColor ?? defaults.fg;
    final bg = backgroundColor ?? defaults.bg;
    final border = borderColor ?? defaults.border;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 11,
        vertical: compact ? 4 : 5,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: border, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: compact ? 13 : 14, color: fg),
            SizedBox(width: compact ? 4 : 5),
          ] else if (showDot) ...[
            Container(
              width: compact ? 6 : 7,
              height: compact ? 6 : 7,
              decoration: BoxDecoration(
                color: fg,
                shape: BoxShape.circle,
              ),
            ),
            SizedBox(width: compact ? 5 : 6),
          ],
          Flexible(
            child: Text(
              statusText(label),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: (compact
                      ? theme.textTheme.labelSmall
                      : theme.textTheme.labelMedium)
                  ?.copyWith(
                color: fg,
                fontWeight: FontWeight.w600,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Circular user avatar that loads [imageUrl] when available and falls back
/// gracefully to [fallbackIcon] if the URL is null, empty, or unreachable.
class GlassAvatar extends StatelessWidget {
  final String? imageUrl;
  final double radius;
  final Color? backgroundColor;
  final Color? iconColor;
  final IconData fallbackIcon;

  const GlassAvatar({
    super.key,
    required this.imageUrl,
    this.radius = 24,
    this.backgroundColor,
    this.iconColor,
    this.fallbackIcon = Icons.person_outline_rounded,
  });

  @override
  Widget build(BuildContext context) {
    final url = imageUrl?.trim();
    final bg = backgroundColor ?? Colors.white.withValues(alpha: 0.22);
    final fg = iconColor ?? Colors.white;
    final fallback = Icon(
      fallbackIcon,
      color: fg,
      size: radius * 1.12,
    );

    return CircleAvatar(
      radius: radius,
      backgroundColor: bg,
      child: url == null || url.isEmpty
          ? fallback
          : ClipOval(
              child: Image.network(
                url,
                width: radius * 2,
                height: radius * 2,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => fallback,
              ),
            ),
    );
  }
}

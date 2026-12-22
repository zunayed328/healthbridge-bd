import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// A coloured shortcut card that lifts slightly under a mouse pointer.
class ServiceTile extends StatefulWidget {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const ServiceTile({
    super.key,
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  State<ServiceTile> createState() => _ServiceTileState();
}

class _ServiceTileState extends State<ServiceTile> {
  bool _active = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final color = widget.color;
    final tint = isDark ? (_active ? 0.30 : 0.20) : (_active ? 0.15 : 0.09);
    final radius = BorderRadius.circular(18);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOut,
      transform: Matrix4.translationValues(0, _active ? -3 : 0, 0),
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          color.withValues(alpha: tint),
          isDark ? AppColors.darkSurface : Colors.white,
        ),
        borderRadius: radius,
        border: Border.all(
          color: color.withValues(
            alpha: _active ? 0.95 : (isDark ? 0.55 : 0.32),
          ),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: _active ? 0.28 : 0.08),
            blurRadius: _active ? 20 : 10,
            offset: Offset(0, _active ? 10 : 4),
          ),
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: radius,
          splashColor: color.withValues(alpha: 0.14),
          highlightColor: color.withValues(alpha: 0.06),
          hoverColor: Colors.transparent,
          onTap: widget.onTap,
          onHover: (value) => setState(() => _active = value),
          onFocusChange: (value) => setState(() => _active = value),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color.lerp(color, Colors.white, 0.16)!,
                        color,
                      ],
                    ),
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: color.withValues(alpha: 0.30),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Icon(widget.icon, color: Colors.white, size: 23),
                ),
                const SizedBox(height: 8),
                Text(
                  widget.label,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    height: 1.35,
                    color: isDark ? Colors.white : AppColors.slateInk,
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

import 'package:flutter/material.dart';

import '../../core/services/auth_service.dart';
import '../localization/app_locale_controller.dart';
import '../theme/app_colors.dart';

/// Windows at least this wide get the sidebar layout.
const double desktopShellBreakpoint = 900;

bool isDesktopWidth(BuildContext context) =>
    MediaQuery.sizeOf(context).width >= desktopShellBreakpoint;

String _text(String bn, String en) =>
    appLocaleController.languageCode == 'bn' ? bn : en;

/// A main page of the signed-in user, listed in the sidebar.
class ShellDestination {
  final IconData icon;
  final IconData activeIcon;
  final String bn;
  final String en;

  const ShellDestination({
    required this.icon,
    required this.activeIcon,
    required this.bn,
    required this.en,
  });
}

/// A sidebar shortcut that opens a page on top of the current one.
class ShellShortcut {
  final IconData icon;
  final String bn;
  final String en;
  final bool emergency;

  /// Completes when the page is closed again.
  final Future<void> Function(NavigatorState navigator) open;

  const ShellShortcut({
    required this.icon,
    required this.bn,
    required this.en,
    required this.open,
    this.emergency = false,
  });

  ShellShortcut.page({
    required this.icon,
    required this.bn,
    required this.en,
    required WidgetBuilder builder,
    this.emergency = false,
  }) : open = ((navigator) =>
            navigator.push<void>(MaterialPageRoute<void>(builder: builder)));
}

/// Marks everything shown inside the desktop content area.
class DesktopShellScope extends InheritedWidget {
  const DesktopShellScope({super.key, required super.child});

  static bool contains(BuildContext context) =>
      context.getInheritedWidgetOfExactType<DesktopShellScope>() != null;

  @override
  bool updateShouldNotify(DesktopShellScope oldWidget) => false;
}

/// Bottom navigation on phones; a top bar and sidebar on wide windows, where
/// pages open next to the sidebar instead of covering it.
class AdaptiveShell extends StatefulWidget {
  final String role;
  final List<ShellDestination> destinations;
  final List<ShellShortcut> shortcuts;
  final int currentIndex;
  final ValueChanged<int> onSelected;
  final Widget body;

  /// Null keeps the phone layout as [body] alone.
  final Widget? bottomNavigationBar;
  final AuthService? authService;

  const AdaptiveShell({
    super.key,
    required this.role,
    required this.destinations,
    required this.currentIndex,
    required this.onSelected,
    required this.body,
    this.shortcuts = const [],
    this.bottomNavigationBar,
    this.authService,
  });

  @override
  State<AdaptiveShell> createState() => _AdaptiveShellState();
}

class _AdaptiveShellState extends State<AdaptiveShell> {
  final _navigatorKey = GlobalKey<NavigatorState>();
  // Keeps what the user typed when the window is resized across the limit.
  final _bodyKey = GlobalKey();
  bool? _collapsed;
  int? _openShortcut;
  bool _signingOut = false;

  void _closeOpenPages() =>
      _navigatorKey.currentState?.popUntil((route) => route.isFirst);

  void _select(int index) {
    _closeOpenPages();
    widget.onSelected(index);
  }

  Future<void> _open(int index) async {
    final navigator = _navigatorKey.currentState;
    if (navigator == null || _openShortcut == index) return;
    _closeOpenPages();
    setState(() => _openShortcut = index);
    await widget.shortcuts[index].open(navigator);
    if (mounted && _openShortcut == index) {
      setState(() => _openShortcut = null);
    }
  }

  Future<void> _logout() async {
    if (_signingOut) return;
    setState(() => _signingOut = true);
    try {
      await (widget.authService ?? AuthService()).logout();
    } finally {
      if (mounted) setState(() => _signingOut = false);
    }
    if (!mounted) return;
    Navigator.of(context, rootNavigator: true)
        .pushNamedAndRemoveUntil('/login', (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    final body = KeyedSubtree(key: _bodyKey, child: widget.body);
    if (!isDesktopWidth(context)) {
      if (widget.bottomNavigationBar == null) return body;
      return Scaffold(
        body: body,
        bottomNavigationBar: widget.bottomNavigationBar,
      );
    }
    final collapsed = _collapsed ?? MediaQuery.sizeOf(context).width < 1100;
    return Scaffold(
      body: AnimatedBuilder(
        animation: appLocaleController,
        builder: (context, content) => Column(
          children: [
            _TopBar(
              role: widget.role,
              collapsed: collapsed,
              signingOut: _signingOut,
              onToggle: () => setState(() => _collapsed = !collapsed),
              onLogout: _logout,
            ),
            Expanded(
              child: Row(
                children: [
                  _Sidebar(
                    collapsed: collapsed,
                    destinations: widget.destinations,
                    shortcuts: widget.shortcuts,
                    currentIndex: widget.currentIndex,
                    openShortcut: _openShortcut,
                    onSelected: _select,
                    onOpen: _open,
                  ),
                  Expanded(child: content!),
                ],
              ),
            ),
          ],
        ),
        child: DesktopShellScope(
          child: ClipRect(
            // Lets the browser's Back button close a page opened inside.
            child: NavigatorPopHandler<Object?>(
              onPopWithResult: (_) => _navigatorKey.currentState?.maybePop(),
              child: Navigator(
                key: _navigatorKey,
                pages: [
                  MaterialPage<void>(
                    key: const ValueKey('desktop-shell-page'),
                    child: body,
                  ),
                ],
                onDidRemovePage: (_) {},
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  final String role;
  final bool collapsed;
  final bool signingOut;
  final VoidCallback onToggle;
  final VoidCallback onLogout;

  const _TopBar({
    required this.role,
    required this.collapsed,
    required this.signingOut,
    required this.onToggle,
    required this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final titleColor = isDark ? Colors.white : AppColors.deepNavy;
    return Material(
      key: const ValueKey('desktop-top-bar'),
      color: isDark ? AppColors.darkSurface : Colors.white,
      child: Container(
        height: 64,
        padding: const EdgeInsets.only(left: 14, right: 20),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: isDark ? AppColors.glassBorderDark : AppColors.divider,
            ),
          ),
        ),
        child: Row(
          children: [
            IconButton(
              key: const ValueKey('desktop-sidebar-toggle'),
              tooltip: collapsed
                  ? _text('মেনু বড় করুন', 'Expand menu')
                  : _text('মেনু ছোট করুন', 'Collapse menu'),
              onPressed: onToggle,
              icon: Icon(
                collapsed ? Icons.menu_rounded : Icons.menu_open_rounded,
                color: titleColor,
              ),
            ),
            const SizedBox(width: 10),
            const HealthBridgeLogo(size: 38),
            const SizedBox(width: 12),
            Text(
              'HealthBridge BD',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
                color: titleColor,
              ),
            ),
            Expanded(
              child: Align(
                alignment: Alignment.centerRight,
                child: _AccountName(color: titleColor),
              ),
            ),
            // Everyone is a patient unless told otherwise, so only staff
            // accounts carry a badge next to the name.
            if (AuthService.normalizeRole(role) != 'patient') ...[
              const SizedBox(width: 12),
              _RoleBadge(role: role),
            ],
            const SizedBox(width: 14),
            const LanguageSwitch(),
            const SizedBox(width: 14),
            OutlinedButton.icon(
              key: const ValueKey('desktop-logout'),
              onPressed: signingOut ? null : onLogout,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 40),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                foregroundColor: isDark
                    ? const Color(0xFFFCA5A5)
                    : AppColors.emergencyCoralDark,
                side: BorderSide(
                  color: AppColors.emergencyCoral.withValues(alpha: 0.45),
                ),
              ),
              icon: const Icon(Icons.logout_rounded, size: 18),
              label: Text(_text('লগআউট', 'Logout')),
            ),
          ],
        ),
      ),
    );
  }
}

class _AccountName extends StatelessWidget {
  final Color color;

  const _AccountName({required this.color});

  @override
  Widget build(BuildContext context) =>
      ValueListenableBuilder<Map<String, dynamic>?>(
        valueListenable: AuthService.profile,
        builder: (context, profile, _) => Text(
          profile?['full_name']?.toString() ?? '',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: color,
                fontWeight: FontWeight.w600,
              ),
        ),
      );
}

class _RoleBadge extends StatelessWidget {
  final String role;

  const _RoleBadge({required this.role});

  @override
  Widget build(BuildContext context) {
    final (icon, label) = switch (AuthService.normalizeRole(role)) {
      'doctor' => (
          Icons.medical_services_outlined,
          _text('ডাক্তার', 'Doctor'),
        ),
      'pharmacy_owner' => (
          Icons.local_pharmacy_outlined,
          _text('ফার্মেসি', 'Pharmacy'),
        ),
      'admin' => (
          Icons.admin_panel_settings_outlined,
          _text('অ্যাডমিন', 'Admin'),
        ),
      _ => (Icons.person_outline_rounded, _text('রোগী', 'Patient')),
    };
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final foreground = isDark ? const Color(0xFF5EEAD4) : AppColors.primaryTeal;
    return Container(
      key: const ValueKey('desktop-role-badge'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.teal.withValues(alpha: isDark ? 0.22 : 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: foreground),
          const SizedBox(width: 6),
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: foreground,
                  fontWeight: FontWeight.w700,
                ),
          ),
        ],
      ),
    );
  }
}

class _Sidebar extends StatelessWidget {
  final bool collapsed;
  final List<ShellDestination> destinations;
  final List<ShellShortcut> shortcuts;
  final int currentIndex;
  final int? openShortcut;
  final ValueChanged<int> onSelected;
  final ValueChanged<int> onOpen;

  const _Sidebar({
    required this.collapsed,
    required this.destinations,
    required this.shortcuts,
    required this.currentIndex,
    required this.openShortcut,
    required this.onSelected,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      key: const ValueKey('desktop-sidebar'),
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      width: collapsed ? 76 : 248,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppColors.deepNavy, Color(0xFF0B2647)],
        ),
      ),
      // Full width from the start, so labels do not squeeze while it opens.
      child: ClipRect(
        child: OverflowBox(
          alignment: Alignment.topLeft,
          minWidth: collapsed ? 76 : 248,
          maxWidth: collapsed ? 76 : 248,
          child: _items(context),
        ),
      ),
    );
  }

  Widget _items(BuildContext context) => Material(
        type: MaterialType.transparency,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
                children: [
                  for (var i = 0; i < destinations.length; i++)
                    _SidebarItem(
                      key: ValueKey('sidebar.${destinations[i].en}'),
                      icon: destinations[i].icon,
                      activeIcon: destinations[i].activeIcon,
                      label: _text(destinations[i].bn, destinations[i].en),
                      selected: openShortcut == null && currentIndex == i,
                      collapsed: collapsed,
                      onTap: () => onSelected(i),
                    ),
                  if (shortcuts.isNotEmpty) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 14, 12, 8),
                      child: collapsed
                          ? Divider(
                              height: 18,
                              color: Colors.white.withValues(alpha: 0.18),
                            )
                          : Text(
                              _text('দ্রুত সেবা', 'Quick access'),
                              maxLines: 1,
                              overflow: TextOverflow.clip,
                              softWrap: false,
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(
                                    color: Colors.white.withValues(alpha: 0.65),
                                  ),
                            ),
                    ),
                    for (var i = 0; i < shortcuts.length; i++)
                      _SidebarItem(
                        key: ValueKey('sidebar.${shortcuts[i].en}'),
                        icon: shortcuts[i].icon,
                        activeIcon: shortcuts[i].icon,
                        label: _text(shortcuts[i].bn, shortcuts[i].en),
                        selected: openShortcut == i,
                        collapsed: collapsed,
                        emergency: shortcuts[i].emergency,
                        onTap: () => onOpen(i),
                      ),
                  ],
                ],
              ),
            ),
            if (!collapsed)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 14),
                child: Text(
                  _text('© ২০২৬ HealthBridge BD', '© 2026 HealthBridge BD'),
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.clip,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: Colors.white.withValues(alpha: 0.65),
                      ),
                ),
              ),
          ],
        ),
      );
}

class _SidebarItem extends StatelessWidget {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool selected;
  final bool collapsed;
  final bool emergency;
  final VoidCallback onTap;

  const _SidebarItem({
    super.key,
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.selected,
    required this.collapsed,
    required this.onTap,
    this.emergency = false,
  });

  @override
  Widget build(BuildContext context) {
    final foreground = selected
        ? Colors.white
        : emergency
            ? const Color(0xFFFCA5A5)
            : Colors.white.withValues(alpha: 0.82);
    final item = Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        excludeSemantics: true,
        onTap: onTap,
        child: Material(
          color: selected
              ? (emergency ? AppColors.emergencyCoralDark : AppColors.teal)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(12),
            hoverColor: Colors.white.withValues(alpha: 0.08),
            focusColor: Colors.white.withValues(alpha: 0.16),
            child: SizedBox(
              height: 46,
              child: Row(
                children: [
                  const SizedBox(width: 14),
                  Icon(selected ? activeIcon : icon,
                      size: 22, color: foreground),
                  if (!collapsed) ...[
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        label,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: foreground,
                              fontWeight:
                                  selected ? FontWeight.w700 : FontWeight.w500,
                            ),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
    return collapsed ? Tooltip(message: label, child: item) : item;
  }
}

/// The app icon with rounded corners.
class HealthBridgeLogo extends StatelessWidget {
  final double size;

  const HealthBridgeLogo({super.key, required this.size});

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.26),
        child: Image.asset(
          'assets/icon/app_icon.png',
          width: size,
          height: size,
          cacheWidth: (size * MediaQuery.devicePixelRatioOf(context)).ceil(),
          filterQuality: FilterQuality.medium,
          excludeFromSemantics: true,
        ),
      );
}

/// Shows both languages at once, with the current one highlighted.
class LanguageSwitch extends StatelessWidget {
  const LanguageSwitch({super.key});

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: appLocaleController,
        builder: (context, _) {
          final isDark = Theme.of(context).brightness == Brightness.dark;
          return Container(
            key: const ValueKey('language-switch'),
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.08)
                  : AppColors.iceCanvas,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isDark ? AppColors.glassBorderDark : AppColors.border,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _option(context, 'bn', 'বাং', 'বাংলা'),
                _option(context, 'en', 'EN', 'English'),
              ],
            ),
          );
        },
      );

  Widget _option(BuildContext context, String code, String label, String name) {
    final selected = appLocaleController.languageCode == code;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    void choose() => appLocaleController.applyServerLanguage(code);
    return Semantics(
      button: true,
      selected: selected,
      label: name,
      excludeSemantics: true,
      onTap: choose,
      child: Material(
        color: selected ? AppColors.primaryTeal : Colors.transparent,
        borderRadius: BorderRadius.circular(9),
        child: InkWell(
          key: ValueKey('language-switch.$code'),
          onTap: choose,
          borderRadius: BorderRadius.circular(9),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Text(
              label,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: selected
                        ? Colors.white
                        : (isDark ? Colors.white70 : AppColors.slateMuted),
                  ),
            ),
          ),
        ),
      ),
    );
  }
}

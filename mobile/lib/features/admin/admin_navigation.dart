import 'package:flutter/material.dart';

import '../../core/services/admin_service.dart';
import '../../shared/widgets/desktop_shell.dart';
import '../settings/settings_screen.dart';
import 'admin_dashboard_screen.dart';
import 'admin_doctors_screen.dart';
import 'admin_emergency_screen.dart';
import 'admin_reports_screen.dart';
import 'admin_users_screen.dart';
import '../../shared/localization/tr.dart';

class AdminNavigation extends StatefulWidget {
  final AdminService? service;

  const AdminNavigation({super.key, this.service});

  @override
  State<AdminNavigation> createState() => _AdminNavigationState();
}

class _AdminNavigationState extends State<AdminNavigation> {
  int _currentIndex = 0;
  late final List<Widget> _screens = [
    AdminDashboardScreen(service: widget.service),
    AdminUsersScreen(service: widget.service),
    AdminDoctorsScreen(service: widget.service),
    AdminEmergencyScreen(service: widget.service),
    AdminReportsScreen(service: widget.service),
    const SettingsScreen(role: 'admin'),
  ];
  static const _destinations = [
    ShellDestination(
      icon: Icons.dashboard_outlined,
      activeIcon: Icons.dashboard,
      bn: 'ওভারভিউ',
      en: 'Overview',
    ),
    ShellDestination(
      icon: Icons.group_outlined,
      activeIcon: Icons.group,
      bn: 'ব্যবহারকারী',
      en: 'Users',
    ),
    ShellDestination(
      icon: Icons.badge_outlined,
      activeIcon: Icons.badge,
      bn: 'ডাক্তার',
      en: 'Doctors',
    ),
    ShellDestination(
      icon: Icons.emergency_outlined,
      activeIcon: Icons.emergency,
      bn: 'জরুরি',
      en: 'Emergency',
    ),
    ShellDestination(
      icon: Icons.flag_outlined,
      activeIcon: Icons.flag,
      bn: 'প্রতিবেদন',
      en: 'Reports',
    ),
    ShellDestination(
      icon: Icons.settings_outlined,
      activeIcon: Icons.settings,
      bn: 'সেটিংস',
      en: 'Settings',
    ),
  ];
  // A tab loads its data the first time it is opened.
  final Set<int> _opened = {0};

  void _select(int index) => setState(() {
        _opened.add(index);
        _currentIndex = index;
      });

  @override
  Widget build(BuildContext context) => AdaptiveShell(
        key: const ValueKey('admin-navigation'),
        role: 'admin',
        currentIndex: _currentIndex,
        onSelected: _select,
        destinations: _destinations,
        body: IndexedStack(
          index: _currentIndex,
          children: [
            for (var i = 0; i < _screens.length; i++)
              _opened.contains(i) ? _screens[i] : const SizedBox.shrink(),
          ],
        ),
        bottomNavigationBar: BottomNavigationBar(
          currentIndex: _currentIndex,
          type: BottomNavigationBarType.fixed,
          selectedFontSize: 11,
          unselectedFontSize: 11,
          onTap: _select,
          items: [
            for (final item in _destinations)
              BottomNavigationBarItem(
                icon: Icon(item.icon),
                activeIcon: Icon(item.activeIcon),
                label: tr(item.bn, item.en),
              ),
          ],
        ),
      );
}

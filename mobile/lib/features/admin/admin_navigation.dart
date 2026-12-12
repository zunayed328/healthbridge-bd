import 'package:flutter/material.dart';

import '../../core/services/admin_service.dart';
import 'admin_dashboard_screen.dart';
import 'admin_reports_screen.dart';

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
    AdminReportsScreen(service: widget.service),
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
        key: const ValueKey('admin-navigation'),
        body: IndexedStack(index: _currentIndex, children: _screens),
        bottomNavigationBar: BottomNavigationBar(
          currentIndex: _currentIndex,
          onTap: (index) => setState(() => _currentIndex = index),
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.dashboard_outlined),
              activeIcon: Icon(Icons.dashboard),
              label: 'ওভারভিউ / Overview',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.flag_outlined),
              activeIcon: Icon(Icons.flag),
              label: 'প্রতিবেদন / Reports',
            ),
          ],
        ),
      );
}

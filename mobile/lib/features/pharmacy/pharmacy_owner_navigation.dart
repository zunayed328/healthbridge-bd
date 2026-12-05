import 'package:flutter/material.dart';

import 'pharmacy_owner_home_screen.dart';
import 'pharmacy_owner_orders_screen.dart';
import 'pharmacy_owner_sos_screen.dart';
import 'pharmacy_owner_stock_screen.dart';
import '../settings/settings_screen.dart';

class PharmacyOwnerNavigation extends StatefulWidget {
  final List<Widget>? screens;

  const PharmacyOwnerNavigation({
    super.key,
    this.screens,
  }) : assert(screens == null || screens.length == 5);

  @override
  State<PharmacyOwnerNavigation> createState() =>
      _PharmacyOwnerNavigationState();
}

class _PharmacyOwnerNavigationState extends State<PharmacyOwnerNavigation> {
  int _currentIndex = 0;
  late final List<Widget> _screens = widget.screens ??
      [
        const PharmacyOwnerHomeScreen(),
        const PharmacyOwnerStockScreen(),
        const PharmacyOwnerOrdersScreen(),
        const PharmacyOwnerSosScreen(),
        const SettingsScreen(role: 'pharmacy'),
      ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _currentIndex, children: _screens),
      bottomNavigationBar: BottomNavigationBar(
        key: const ValueKey('pharmacy-owner-navigation'),
        currentIndex: _currentIndex,
        onTap: (index) => setState(() => _currentIndex = index),
        type: BottomNavigationBarType.fixed,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home_outlined),
            activeIcon: Icon(Icons.home),
            label: 'হোম / Home',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.inventory_2_outlined),
            activeIcon: Icon(Icons.inventory_2),
            label: 'স্টক / Stock',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.receipt_long_outlined),
            activeIcon: Icon(Icons.receipt_long),
            label: 'অর্ডার / Orders',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.emergency_outlined),
            activeIcon: Icon(Icons.emergency),
            label: 'SOS',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.settings_outlined),
            activeIcon: Icon(Icons.settings),
            label: 'সেটিংস / Settings',
          ),
        ],
      ),
    );
  }
}

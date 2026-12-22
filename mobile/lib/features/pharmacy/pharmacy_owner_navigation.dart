import 'package:flutter/material.dart';

import 'pharmacy_owner_home_screen.dart';
import 'pharmacy_owner_orders_screen.dart';
import 'pharmacy_owner_sos_screen.dart';
import 'pharmacy_owner_stock_screen.dart';
import '../settings/settings_screen.dart';
import '../sos/blood_request_screen.dart';
import '../../shared/widgets/desktop_shell.dart';
import '../../shared/localization/tr.dart';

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
  int _stockVersion = 0;
  final _stock = OwnerStockController();

  void _open(int index) => setState(() => _currentIndex = index);

  List<Widget> get _screens =>
      widget.screens ??
      [
        PharmacyOwnerHomeScreen(
          // Fresh totals after every stock change.
          key: ValueKey('owner-home-$_stockVersion'),
          onOpenTab: _open,
          onOpenStock: (group) {
            _stock.show(group);
            _open(1);
          },
          onAddMedicine: () {
            _open(1);
            _stock.requestAdd();
          },
        ),
        PharmacyOwnerStockScreen(
          controller: _stock,
          onChanged: () => setState(() => _stockVersion++),
        ),
        const PharmacyOwnerOrdersScreen(),
        const PharmacyOwnerSosScreen(),
        const SettingsScreen(role: 'pharmacy'),
      ];

  @override
  void dispose() {
    _stock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AdaptiveShell(
      role: 'pharmacy_owner',
      currentIndex: _currentIndex,
      onSelected: (index) => setState(() => _currentIndex = index),
      destinations: const [
        ShellDestination(
          icon: Icons.home_outlined,
          activeIcon: Icons.home,
          bn: 'হোম',
          en: 'Home',
        ),
        ShellDestination(
          icon: Icons.inventory_2_outlined,
          activeIcon: Icons.inventory_2,
          bn: 'স্টক',
          en: 'Stock',
        ),
        ShellDestination(
          icon: Icons.receipt_long_outlined,
          activeIcon: Icons.receipt_long,
          bn: 'অর্ডার',
          en: 'Orders',
        ),
        ShellDestination(
          icon: Icons.emergency_outlined,
          activeIcon: Icons.emergency,
          bn: 'জরুরি SOS',
          en: 'SOS requests',
        ),
        ShellDestination(
          icon: Icons.settings_outlined,
          activeIcon: Icons.settings,
          bn: 'সেটিংস',
          en: 'Settings',
        ),
      ],
      shortcuts: [
        ShellShortcut.page(
          icon: Icons.bloodtype_outlined,
          bn: 'রক্তের অনুরোধ',
          en: 'Blood requests',
          builder: (_) => const BloodRequestScreen(),
        ),
      ],
      body: IndexedStack(index: _currentIndex, children: _screens),
      bottomNavigationBar: BottomNavigationBar(
        key: const ValueKey('pharmacy-owner-navigation'),
        currentIndex: _currentIndex,
        onTap: (index) => setState(() => _currentIndex = index),
        type: BottomNavigationBarType.fixed,
        items: [
          BottomNavigationBarItem(
            icon: const Icon(Icons.home_outlined),
            activeIcon: const Icon(Icons.home),
            label: tr('হোম', 'Home'),
          ),
          BottomNavigationBarItem(
            icon: const Icon(Icons.inventory_2_outlined),
            activeIcon: const Icon(Icons.inventory_2),
            label: tr('স্টক', 'Stock'),
          ),
          BottomNavigationBarItem(
            icon: const Icon(Icons.receipt_long_outlined),
            activeIcon: const Icon(Icons.receipt_long),
            label: tr('অর্ডার', 'Orders'),
          ),
          const BottomNavigationBarItem(
            icon: Icon(Icons.emergency_outlined),
            activeIcon: Icon(Icons.emergency),
            label: 'SOS',
          ),
          BottomNavigationBarItem(
            icon: const Icon(Icons.settings_outlined),
            activeIcon: const Icon(Icons.settings),
            label: tr('সেটিংস', 'Settings'),
          ),
        ],
      ),
    );
  }
}

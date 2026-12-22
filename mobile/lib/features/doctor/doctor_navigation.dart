import 'package:flutter/material.dart';

import '../../shared/widgets/desktop_shell.dart';
import '../settings/settings_screen.dart';
import '../sos/blood_request_screen.dart';
import '../sos/sos_screen.dart';
import 'doctor_workspace_screen.dart';

/// The doctor workspace: alone on phones, with a sidebar on wide windows.
class DoctorNavigation extends StatefulWidget {
  final Widget Function(Key key)? workspaceBuilder;

  const DoctorNavigation({super.key, this.workspaceBuilder});

  @override
  State<DoctorNavigation> createState() => _DoctorNavigationState();
}

class _DoctorNavigationState extends State<DoctorNavigation> {
  final _workspaceKey = GlobalKey();
  int _currentIndex = 0;

  Future<void> _run(
    Future<void> Function(DoctorWorkspaceActions workspace) action,
  ) async {
    final workspace = _workspaceKey.currentState;
    if (workspace is DoctorWorkspaceActions) {
      await action(workspace as DoctorWorkspaceActions);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Phones reach the settings from the workspace itself.
    final index = isDesktopWidth(context) ? _currentIndex : 0;
    return AdaptiveShell(
      role: 'doctor',
      currentIndex: index,
      onSelected: (value) => setState(() => _currentIndex = value),
      destinations: const [
        ShellDestination(
          icon: Icons.space_dashboard_outlined,
          activeIcon: Icons.space_dashboard,
          bn: 'ওয়ার্কস্পেস',
          en: 'Workspace',
        ),
        ShellDestination(
          icon: Icons.settings_outlined,
          activeIcon: Icons.settings,
          bn: 'সেটিংস',
          en: 'Settings',
        ),
      ],
      shortcuts: [
        ShellShortcut(
          icon: Icons.edit_note_outlined,
          bn: 'ই-প্রেসক্রিপশন লিখুন',
          en: 'Write e-prescription',
          open: (_) => _run((workspace) => workspace.writePrescription()),
        ),
        ShellShortcut(
          icon: Icons.badge_outlined,
          bn: 'আমার ডাক্তার প্রোফাইল',
          en: 'My doctor profile',
          open: (_) => _run((workspace) => workspace.openProfile()),
        ),
        ShellShortcut.page(
          icon: Icons.bloodtype_outlined,
          bn: 'রক্তের অনুরোধ',
          en: 'Blood requests',
          builder: (_) => const BloodRequestScreen(),
        ),
        ShellShortcut.page(
          icon: Icons.emergency_outlined,
          bn: 'জরুরি SOS',
          en: 'Emergency SOS',
          emergency: true,
          builder: (_) => const SosScreen(),
        ),
      ],
      body: IndexedStack(
        index: index,
        children: [
          widget.workspaceBuilder?.call(_workspaceKey) ??
              DoctorWorkspaceScreen(key: _workspaceKey),
          if (index == 1) const SettingsScreen(role: 'doctor'),
        ],
      ),
    );
  }
}

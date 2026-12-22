import 'package:flutter/material.dart';

import '../localization/app_locale_controller.dart';
import 'desktop_shell.dart';

class AppLocaleToggle extends StatelessWidget {
  const AppLocaleToggle({super.key});

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: appLocaleController,
        builder: (context, _) {
          // The desktop top bar already has a language switch.
          if (DesktopShellScope.contains(context)) {
            return const SizedBox.shrink();
          }
          final isBengali = appLocaleController.languageCode == 'bn';
          return TextButton(
            onPressed: () => appLocaleController.applyServerLanguage(
              isBengali ? 'en' : 'bn',
            ),
            child: Text(
              isBengali ? 'বাংলা' : 'EN',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          );
        },
      );
}

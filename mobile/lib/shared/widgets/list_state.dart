import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../../shared/localization/tr.dart';

class ListStateView extends StatelessWidget {
  final bool loading;
  final String? error;
  final bool isEmpty;
  final VoidCallback onRetry;
  final Widget? child;
  final String emptyMessage;

  const ListStateView({
    super.key,
    required this.loading,
    required this.error,
    required this.isEmpty,
    required this.onRetry,
    required this.emptyMessage,
    this.child,
  });

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator());
    if (error != null) {
      return Center(
        child: Card(
          margin: const EdgeInsets.all(16),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.cloud_off_outlined,
                    size: 42, color: AppColors.danger),
                const SizedBox(height: 8),
                Text(serverText(error), textAlign: TextAlign.center),
                const SizedBox(height: 4),
                Text(
                  tr('সংযোগ পরীক্ষা করে আবার চেষ্টা করুন',
                      'Check your connection and try again'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.mutedOn(context)),
                ),
                TextButton(
                  onPressed: onRetry,
                  child: Text(tr('আবার চেষ্টা করুন', 'Retry')),
                ),
              ],
            ),
          ),
        ),
      );
    }
    if (isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.inbox_outlined,
                size: 48, color: AppColors.mutedOn(context)),
            const SizedBox(height: 8),
            Text(emptyMessage),
          ],
        ),
      );
    }
    return child ?? const SizedBox.shrink();
  }
}

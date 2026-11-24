import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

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
                Text(error!, textAlign: TextAlign.center),
                const SizedBox(height: 4),
                const Text(
                  'সংযোগ পরীক্ষা করে আবার চেষ্টা করুন',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textSecondary),
                ),
                TextButton(
                  onPressed: onRetry,
                  child: const Text('আবার চেষ্টা করুন / Retry'),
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
            const Icon(Icons.inbox_outlined,
                size: 48, color: AppColors.textSecondary),
            const SizedBox(height: 8),
            Text(emptyMessage),
          ],
        ),
      );
    }
    return child ?? const SizedBox.shrink();
  }
}

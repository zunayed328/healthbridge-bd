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
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 48, color: AppColors.danger),
            const SizedBox(height: 8),
            Text(error!, textAlign: TextAlign.center),
            TextButton(
                onPressed: onRetry, child: const Text('আবার চেষ্টা করুন')),
          ],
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

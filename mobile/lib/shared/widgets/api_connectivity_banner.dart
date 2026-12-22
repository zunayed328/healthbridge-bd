import 'package:flutter/material.dart';
import '../../core/services/api_service.dart';
import '../../shared/localization/tr.dart';

class ApiConnectivityBanner extends StatefulWidget {
  final Widget child;

  const ApiConnectivityBanner({super.key, required this.child});

  @override
  State<ApiConnectivityBanner> createState() => _ApiConnectivityBannerState();
}

class _ApiConnectivityBannerState extends State<ApiConnectivityBanner> {
  bool _retrying = false;

  Future<void> _retry() async {
    if (_retrying) return;
    setState(() => _retrying = true);
    try {
      await ApiService().retryConnection();
    } finally {
      if (mounted) setState(() => _retrying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: ApiService().connectionUnavailable,
      builder: (context, unavailable, _) => Column(
        children: [
          if (unavailable)
            Material(
              key: const ValueKey('api-connectivity-banner'),
              color: Theme.of(context).colorScheme.errorContainer,
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.cloud_off_outlined),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          tr('সার্ভারে সংযোগ নেই', 'Cannot reach the server'),
                          key: const ValueKey('api-connectivity-message'),
                        ),
                      ),
                      TextButton(
                        key: const ValueKey('api-connectivity-retry'),
                        onPressed: _retrying ? null : _retry,
                        child: _retrying
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : Text(tr('আবার চেষ্টা', 'Retry')),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          Expanded(child: widget.child),
        ],
      ),
    );
  }
}

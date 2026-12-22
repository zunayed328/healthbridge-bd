import 'package:flutter/material.dart';
import '../../shared/widgets/glass_components.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/services/payment_service.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/localization/tr.dart';

class PaymentCheckoutScreen extends StatefulWidget {
  final String targetType;
  final String targetId;
  final double amount;
  final String title;
  final PaymentService? service;

  const PaymentCheckoutScreen({
    super.key,
    required this.targetType,
    required this.targetId,
    required this.amount,
    required this.title,
    this.service,
  });

  @override
  State<PaymentCheckoutScreen> createState() => _PaymentCheckoutScreenState();
}

class _PaymentCheckoutScreenState extends State<PaymentCheckoutScreen> {
  late final _service = widget.service ?? PaymentService();
  Map<String, dynamic>? _payment;
  bool _loading = true;
  bool _completing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final payment = await _service.initialize(
        targetType: widget.targetType,
        targetId: widget.targetId,
      );
      if (!mounted) return;
      setState(() => _payment = payment);
      final checkoutUrl = payment['checkout_url']?.toString();
      if (checkoutUrl != null && checkoutUrl.isNotEmpty) {
        final launched = await launchUrl(
          Uri.parse(checkoutUrl),
          mode: LaunchMode.externalApplication,
        );
        if (!launched && mounted) {
          setState(() => _error = tr('SSLCommerz চেকআউট খোলা যায়নি।',
              'Could not open SSLCommerz checkout.'));
        }
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = _service.errorMessage(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _refreshStatus() async {
    final paymentId = _payment?['payment_id']?.toString();
    if (paymentId == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final payment = await _service.getStatus(paymentId);
      if (!mounted) return;
      setState(() => _payment = payment);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = _service.errorMessage(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _simulate(String result) async {
    final paymentId = _payment?['payment_id']?.toString();
    if (paymentId == null) return;
    setState(() {
      _completing = true;
      _error = null;
    });
    try {
      final payment = await _service.completeSandbox(
        paymentId: paymentId,
        result: result,
      );
      if (!mounted) return;
      setState(() => _payment = {...?_payment, ...payment});
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = _service.errorMessage(error));
    } finally {
      if (mounted) setState(() => _completing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final mode = _payment?['mode']?.toString() ?? '';
    final status = _payment?['status']?.toString() ?? 'pending';
    final simulation = mode == 'sandbox_simulation';
    final sandbox =
        mode == 'sandbox_simulation' || mode == 'sslcommerz_sandbox';
    return Scaffold(
      appBar: AppBar(
        leading: const HealthBridgeBackButton(),
        title: Text(tr('চেকআউট', 'Checkout')),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            color: AppColors.warningOn(context),
            child: ListTile(
              leading: const Icon(Icons.info_outline, color: AppColors.warning),
              title: Text(sandbox
                  ? tr('স্যান্ডবক্স ডেমো, আসল টাকা নয়',
                      'Sandbox - demo, no real money')
                  : 'SSLCommerz'),
              subtitle: Text(
                sandbox
                    ? tr(
                        'স্যান্ডবক্স ডেমো, আসল টাকা নয়। বিকাশ, নগদ ও কার্ডের পেমেন্ট শুধু দেখানোর জন্য।',
                        'Sandbox - demo, no real money. bKash/Nagad/Card options may be simulated.')
                    : tr(
                        'আসল পেমেন্ট: টাকা কাটা হতে পারে। বিকাশ, নগদ ও কার্ডের পেমেন্ট SSLCommerz পরিচালনা করে।',
                        'Live payment: real money may be charged. bKash, Nagad, and card payments are handled by SSLCommerz.'),
              ),
            ),
          ),
          Card(
            child: ListTile(
              title: Text(serverText(widget.title)),
              subtitle: Text(tr('অবস্থা: ${statusText(status)}',
                  'Status: ${statusText(status)}')),
              trailing: Text(
                '৳${_payment?['amount'] ?? widget.amount.toStringAsFixed(2)}',
                style: TextStyle(
                  color: AppColors.accentOn(context),
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          if (_loading) const LinearProgressIndicator(),
          if (_error != null)
            Card(
              color: AppColors.dangerOn(context),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(_error!),
              ),
            ),
          if (simulation && status == 'pending') ...[
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _completing ? null : () => _simulate('success'),
              child: Text(tr('সফল স্যান্ডবক্স পেমেন্ট দেখান',
                  'Simulate successful sandbox payment')),
            ),
            OutlinedButton(
              onPressed: _completing ? null : () => _simulate('fail'),
              child: Text(tr('ব্যর্থ স্যান্ডবক্স পেমেন্ট দেখান',
                  'Simulate failed sandbox payment')),
            ),
          ],
          if (!simulation && _payment != null)
            OutlinedButton.icon(
              onPressed: _loading ? null : _refreshStatus,
              icon: const Icon(Icons.refresh),
              label: Text(tr('চেকআউট থেকে ফিরেছি · অবস্থা দেখুন',
                  'I returned from checkout · Check status')),
            ),
          if (status == 'paid')
            Card(
              color: AppColors.successOn(context),
              child: ListTile(
                leading:
                    const Icon(Icons.check_circle, color: AppColors.success),
                title: Text(tr('পেমেন্ট নিশ্চিত হয়েছে', 'Payment confirmed')),
              ),
            ),
          const SizedBox(height: 12),
          Text(
            _payment?['notice'] != null
                ? serverText(_payment?['notice'])
                : tr('সার্ভার নিশ্চিত না করা পর্যন্ত পেমেন্ট সম্পন্ন নয়।',
                    'Payment is not complete until server status is confirmed.'),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

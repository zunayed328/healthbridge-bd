import 'package:flutter/material.dart';
import '../../shared/widgets/glass_components.dart';
import '../../core/services/demo_service.dart';
import '../../shared/theme/app_colors.dart';

class DemoCheckoutScreen extends StatefulWidget {
  final String appointmentId;
  final int fee;
  final String doctorName;
  final DemoService? service;

  const DemoCheckoutScreen({
    super.key,
    required this.appointmentId,
    required this.fee,
    required this.doctorName,
    this.service,
  });

  @override
  State<DemoCheckoutScreen> createState() => _DemoCheckoutScreenState();
}

class _DemoCheckoutScreenState extends State<DemoCheckoutScreen> {
  late final DemoService _service = widget.service ?? DemoService();
  bool _paying = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: const HealthBridgeBackButton(),
        title: const Text('ডেমো চেকআউট'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Card(
              color: AppColors.warningLight,
              child: ListTile(
                leading: Icon(Icons.science_outlined, color: AppColors.warning),
                title: Text('DEMO · কোনো বাস্তব অর্থ নেওয়া হবে না'),
                subtitle: Text('Demo only · No real payment is processed.'),
              ),
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(widget.doctorName,
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 16)),
                    const SizedBox(height: 8),
                    const Text('নমুনা ডেটা · Sample data'),
                    const SizedBox(height: 8),
                    Text('Appointment: ${widget.appointmentId}',
                        style: const TextStyle(
                            fontSize: 11, color: AppColors.textSecondary)),
                    const Divider(),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('পরামর্শ ফি'),
                        Text('৳${widget.fee}',
                            style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: AppColors.primary)),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const Spacer(),
            ElevatedButton(
              onPressed: _paying ? null : _payDemo,
              child: _paying
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text('ডেমো পেমেন্ট · ৳${widget.fee}'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _payDemo() async {
    setState(() => _paying = true);
    try {
      final payment = await _service.createDemoPayment(
        appointmentId: widget.appointmentId,
      );
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => DemoPaymentSuccessScreen(
            paymentId: payment['payment_id']?.toString() ?? '',
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ডেমো পেমেন্ট সম্পন্ন হয়নি')),
      );
    } finally {
      if (mounted) setState(() => _paying = false);
    }
  }
}

class DemoPaymentSuccessScreen extends StatelessWidget {
  final String paymentId;

  const DemoPaymentSuccessScreen({super.key, required this.paymentId});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: const HealthBridgeBackButton(),
        title: const Text('পেমেন্ট সফল'),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircleAvatar(
                radius: 44,
                backgroundColor: AppColors.successLight,
                child: Icon(Icons.check, size: 52, color: AppColors.success),
              ),
              const SizedBox(height: 16),
              const Text(
                'নমুনা অ্যাপয়েন্টমেন্ট নিশ্চিত',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                'DEMO · No real money was charged.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              const Chip(label: Text('DEMO appointment · নমুনা')),
              const SizedBox(height: 8),
              Text('Payment ID: $paymentId',
                  style: const TextStyle(
                      fontSize: 12, color: AppColors.textSecondary)),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('ফিরে যান'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

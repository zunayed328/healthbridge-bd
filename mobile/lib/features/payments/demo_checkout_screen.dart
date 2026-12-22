import 'package:flutter/material.dart';
import '../../shared/widgets/glass_components.dart';
import '../../core/services/demo_service.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/localization/tr.dart';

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
        title: Text(tr('ডেমো চেকআউট', 'Demo checkout')),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              color: AppColors.warningOn(context),
              child: ListTile(
                leading: const Icon(Icons.science_outlined,
                    color: AppColors.warning),
                title: Text(tr('কোনো আসল টাকা নেওয়া হবে না',
                    'No real money will be charged')),
                subtitle:
                    Text(tr('এটি ডেমো পেমেন্ট।', 'This is a demo payment.')),
              ),
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(serverText(widget.doctorName),
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 16)),
                    const SizedBox(height: 8),
                    Text(
                        tr('অ্যাপয়েন্টমেন্ট: ${widget.appointmentId}',
                            'Appointment: ${widget.appointmentId}'),
                        style: TextStyle(
                            fontSize: 11, color: AppColors.mutedOn(context))),
                    const Divider(),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(tr('পরামর্শ ফি', 'Consultation fee')),
                        Text('৳${widget.fee}',
                            style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: AppColors.accentOn(context))),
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
                  : Text(tr('ডেমো পেমেন্ট · ৳${widget.fee}',
                      'Demo payment · ৳${widget.fee}')),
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
        SnackBar(
            content: Text(tr('ডেমো পেমেন্ট সম্পন্ন হয়নি',
                'The demo payment did not complete'))),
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
        title: Text(tr('পেমেন্ট সফল', 'Payment successful')),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(
                radius: 44,
                backgroundColor: AppColors.successOn(context),
                child:
                    const Icon(Icons.check, size: 52, color: AppColors.success),
              ),
              const SizedBox(height: 16),
              Text(
                tr('অ্যাপয়েন্টমেন্ট নিশ্চিত', 'Appointment confirmed'),
                style:
                    const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(
                tr('ডেমো পেমেন্ট · কোনো আসল টাকা নেওয়া হয়নি।',
                    'Demo payment · No real money was charged.'),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(tr('পেমেন্ট আইডি: $paymentId', 'Payment ID: $paymentId'),
                  style: TextStyle(
                      fontSize: 12, color: AppColors.mutedOn(context))),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(tr('ফিরে যান', 'Go back')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

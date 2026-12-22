import 'dart:async';
import 'package:flutter/material.dart';
import '../../shared/widgets/glass_components.dart';
import '../../core/services/demo_service.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/localization/tr.dart';

class DemoVideoCallScreen extends StatefulWidget {
  final DemoAppointment appointment;

  const DemoVideoCallScreen({super.key, required this.appointment});

  @override
  State<DemoVideoCallScreen> createState() => _DemoVideoCallScreenState();
}

class _DemoVideoCallScreenState extends State<DemoVideoCallScreen> {
  Timer? _timer;
  int _elapsedSeconds = 0;
  bool _muted = false;
  bool _cameraEnabled = true;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _elapsedSeconds++);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String get _formattedDuration {
    final minutes = (_elapsedSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (_elapsedSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.primaryDark,
      appBar: AppBar(
        leading: const HealthBridgeBackButton(),
        title: Text(tr('ডেমো ভিডিও কল', 'Demo video call')),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                tr('ডেমো কল, আসল ভিডিও নেই', 'Demo call, no real video'),
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 16),
              ),
            ),
            Expanded(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _cameraEnabled ? Icons.videocam : Icons.videocam_off,
                      size: 64,
                      color: Colors.white,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      serverText(widget.appointment.doctorName),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _formattedDuration,
                      key: const ValueKey('call-timer'),
                      style: const TextStyle(color: Colors.white),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  IconButton.filledTonal(
                    key: const ValueKey('mute-control'),
                    tooltip: _muted
                        ? tr('শব্দ চালু করুন', 'Unmute')
                        : tr('শব্দ বন্ধ করুন', 'Mute'),
                    onPressed: () => setState(() => _muted = !_muted),
                    icon: Icon(_muted ? Icons.mic_off : Icons.mic),
                  ),
                  IconButton.filledTonal(
                    key: const ValueKey('camera-control'),
                    tooltip: _cameraEnabled
                        ? tr('ক্যামেরা বন্ধ করুন', 'Turn camera off')
                        : tr('ক্যামেরা চালু করুন', 'Turn camera on'),
                    onPressed: () =>
                        setState(() => _cameraEnabled = !_cameraEnabled),
                    icon: Icon(
                      _cameraEnabled ? Icons.videocam : Icons.videocam_off,
                    ),
                  ),
                  IconButton.filled(
                    key: const ValueKey('end-call-control'),
                    tooltip: tr('ডেমো কল শেষ করুন', 'End demo call'),
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.danger,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.call_end),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

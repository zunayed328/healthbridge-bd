import 'package:flutter/material.dart';
import '../../shared/widgets/glass_components.dart';
import '../../core/services/demo_service.dart';
import '../../shared/theme/app_colors.dart';
import 'demo_video_call_screen.dart';

class WaitingRoomScreen extends StatefulWidget {
  final DemoAppointment appointment;

  const WaitingRoomScreen({super.key, required this.appointment});

  @override
  State<WaitingRoomScreen> createState() => _WaitingRoomScreenState();
}

class _WaitingRoomScreenState extends State<WaitingRoomScreen> {
  bool _cameraEnabled = true;
  bool _microphoneEnabled = true;

  @override
  Widget build(BuildContext context) {
    final appointment = widget.appointment;
    return Scaffold(
      appBar: AppBar(
        leading: const HealthBridgeBackButton(),
        title: const Text('অপেক্ষার কক্ষ / Waiting room'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Chip(
            avatar: Icon(Icons.science_outlined),
            label: Text('ডেমো · Sample data'),
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'অ্যাপয়েন্টমেন্টের সারাংশ / Appointment summary',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  Text(appointment.doctorName),
                  Text(appointment.specialty),
                  Text('${appointment.date} · ${appointment.time}'),
                  Text(
                    '${appointment.consultationType} · ৳${appointment.fee}',
                  ),
                ],
              ),
            ),
          ),
          const Card(
            child: ListTile(
              leading: Icon(Icons.people_outline),
              title: Text('সারির অবস্থান / Queue position'),
              subtitle: Text('ডেমোতে লাইভ সারি যুক্ত নেই / Not connected'),
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'ক্যামেরা ও শব্দ পরীক্ষা / Camera and sound test',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          const Padding(
            padding: EdgeInsets.only(top: 4, bottom: 8),
            child: Text(
              'ডেমো UI মাত্র; ডিভাইসের ক্যামেরা বা মাইক্রোফোন পরীক্ষা করা হয় না।',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ),
          SwitchListTile(
            secondary: Icon(
              _cameraEnabled ? Icons.videocam : Icons.videocam_off,
            ),
            title: const Text('ক্যামেরা / Camera'),
            subtitle: Text(_cameraEnabled ? 'চালু / On' : 'বন্ধ / Off'),
            value: _cameraEnabled,
            onChanged: (value) => setState(() => _cameraEnabled = value),
          ),
          SwitchListTile(
            secondary: Icon(
              _microphoneEnabled ? Icons.mic : Icons.mic_off,
            ),
            title: const Text('শব্দ / Sound'),
            subtitle: Text(_microphoneEnabled ? 'চালু / On' : 'বন্ধ / Off'),
            value: _microphoneEnabled,
            onChanged: (value) => setState(() => _microphoneEnabled = value),
          ),
          const SizedBox(height: 12),
          ElevatedButton.icon(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => DemoVideoCallScreen(appointment: appointment),
              ),
            ),
            icon: const Icon(Icons.video_call_outlined),
            label: const Text('ডেমো কলে প্রবেশ করুন / Join demo call'),
          ),
          const SizedBox(height: 24),
          const Center(
            child: Text(
              'BUBT capstone prototype',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}

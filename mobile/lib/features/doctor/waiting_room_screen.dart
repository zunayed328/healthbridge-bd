import 'package:flutter/material.dart';
import '../../shared/widgets/glass_components.dart';
import '../../core/services/demo_service.dart';
import '../../shared/theme/app_colors.dart';
import 'demo_video_call_screen.dart';
import '../../shared/localization/tr.dart';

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
        title: Text(tr('অপেক্ষার কক্ষ', 'Waiting room')),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Chip(
            avatar: const Icon(Icons.science_outlined),
            label: Text(tr('ডেমো', 'Demo')),
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr('অ্যাপয়েন্টমেন্টের সারাংশ', 'Appointment summary'),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  Text(serverText(appointment.doctorName)),
                  Text(serverText(appointment.specialty)),
                  Text('${appointment.date} · ${appointment.time}'),
                  Text(
                    '${serverText(appointment.consultationType)} · ৳${appointment.fee}',
                  ),
                ],
              ),
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.people_outline),
              title: Text(tr('সারির অবস্থান / Queue position',
                  'সারির অবস্থান / Queue position')),
              subtitle: Text(tr('ডেমোতে লাইভ সারি যুক্ত নেই', 'Not connected')),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            tr('ক্যামেরা ও শব্দ পরীক্ষা', 'Camera and sound test'),
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 8),
            child: Text(
              tr('ডেমো UI মাত্র; ডিভাইসের ক্যামেরা বা মাইক্রোফোন পরীক্ষা করা হয় না।',
                  'This is a demo screen; the device camera and microphone are not tested.'),
              style: TextStyle(color: AppColors.mutedOn(context)),
            ),
          ),
          SwitchListTile(
            secondary: Icon(
              _cameraEnabled ? Icons.videocam : Icons.videocam_off,
            ),
            title: Text(tr('ক্যামেরা', 'Camera')),
            subtitle:
                Text(_cameraEnabled ? tr('চালু', 'On') : tr('বন্ধ', 'Off')),
            value: _cameraEnabled,
            onChanged: (value) => setState(() => _cameraEnabled = value),
          ),
          SwitchListTile(
            secondary: Icon(
              _microphoneEnabled ? Icons.mic : Icons.mic_off,
            ),
            title: Text(tr('শব্দ', 'Sound')),
            subtitle:
                Text(_microphoneEnabled ? tr('চালু', 'On') : tr('বন্ধ', 'Off')),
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
            label: Text(tr('ডেমো কলে প্রবেশ করুন', 'Join demo call')),
          ),
        ],
      ),
    );
  }
}

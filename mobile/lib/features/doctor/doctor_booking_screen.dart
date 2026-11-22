import 'package:flutter/material.dart';
import '../../core/services/demo_service.dart';
import '../../shared/theme/app_colors.dart';
import '../payments/demo_checkout_screen.dart';

class DoctorBookingScreen extends StatefulWidget {
  final DemoDoctor doctor;
  const DoctorBookingScreen({super.key, required this.doctor});

  @override
  State<DoctorBookingScreen> createState() => _DoctorBookingScreenState();
}

class _DoctorBookingScreenState extends State<DoctorBookingScreen> {
  int _selectedDate = 0;
  String _selectedTime = '10:30 AM';
  String _consultationType = 'ভিডিও';
  bool _booking = false;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    return Scaffold(
      appBar: AppBar(title: const Text('ডাক্তারের প্রোফাইল')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            width: double.infinity,
            color: AppColors.warningLight,
            padding: const EdgeInsets.all(8),
            child: const Text(
              'নমুনা ডেটা · Sample data',
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: const CircleAvatar(
                backgroundColor: AppColors.primaryLight,
                child: Icon(Icons.person, color: AppColors.primary),
              ),
              title: Text(widget.doctor.name,
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle:
                  Text('${widget.doctor.specialty}\n${widget.doctor.hospital}'),
              trailing: Text('৳${widget.doctor.fee}',
                  style: const TextStyle(
                      color: AppColors.primary, fontWeight: FontWeight.bold)),
            ),
          ),
          const SizedBox(height: 16),
          const Text('তারিখ নির্বাচন',
              style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          SizedBox(
            height: 72,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: 7,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, index) {
                final date = now.add(Duration(days: index));
                final selected = _selectedDate == index;
                return ChoiceChip(
                  labelPadding: const EdgeInsets.symmetric(horizontal: 8),
                  label: Text('${date.day}\n${[
                    'রবি',
                    'সোম',
                    'মঙ্গল',
                    'বুধ',
                    'বৃহঃ',
                    'শুক্র',
                    'শনি'
                  ][date.weekday % 7]}'),
                  selected: selected,
                  onSelected: (_) => setState(() => _selectedDate = index),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          const Text('সময়', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: ['10:30 AM', '12:00 PM', '4:30 PM', '7:00 PM']
                .map((time) => ChoiceChip(
                      label: Text(time),
                      selected: _selectedTime == time,
                      onSelected: (_) => setState(() => _selectedTime = time),
                    ))
                .toList(),
          ),
          const SizedBox(height: 12),
          const Text('পরামর্শের ধরন',
              style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'ভিডিও', label: Text('ভিডিও')),
              ButtonSegment(value: 'ক্লিনিক', label: Text('ক্লিনিক')),
            ],
            selected: {_consultationType},
            onSelectionChanged: (value) =>
                setState(() => _consultationType = value.first),
          ),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: _booking
                ? null
                : () async {
                    setState(() => _booking = true);
                    try {
                      final nowDate = now.add(Duration(days: _selectedDate));
                      final date =
                          '${nowDate.year}-${nowDate.month.toString().padLeft(2, '0')}-${nowDate.day.toString().padLeft(2, '0')}';
                      final appointment = await DemoService().createAppointment(
                        doctorId: widget.doctor.id,
                        date: date,
                        time: _selectedTime,
                        consultationType: _consultationType,
                      );
                      if (!context.mounted) return;
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => DemoCheckoutScreen(
                            appointmentId: appointment.id,
                            fee: appointment.fee,
                            doctorName: appointment.doctorName,
                          ),
                        ),
                      );
                    } catch (_) {
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('বুকিং সম্পন্ন হয়নি')),
                      );
                    } finally {
                      if (mounted) setState(() => _booking = false);
                    }
                  },
            child: _booking
                ? const SizedBox(
                    height: 18,
                    width: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('বুকিং করুন'),
          ),
        ],
      ),
    );
  }
}

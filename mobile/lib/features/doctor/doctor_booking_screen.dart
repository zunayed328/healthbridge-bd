import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../../core/services/demo_service.dart';
import '../../core/services/payment_service.dart';
import '../../shared/theme/app_colors.dart';
import '../payments/payment_checkout_screen.dart';

class DoctorBookingScreen extends StatefulWidget {
  final DemoDoctor doctor;
  final DemoService? service;
  final PaymentService? paymentService;

  const DoctorBookingScreen({
    super.key,
    required this.doctor,
    this.service,
    this.paymentService,
  });

  @override
  State<DoctorBookingScreen> createState() => _DoctorBookingScreenState();
}

class _DoctorBookingScreenState extends State<DoctorBookingScreen> {
  late final DemoService _service = widget.service ?? DemoService();
  int _selectedDate = 0;
  String _selectedTime = '';
  List<DoctorTimeSlot> _slots = [];
  bool _loadingSlots = true;
  String? _slotError;
  String _consultationType = 'ভিডিও';
  bool _booking = false;

  @override
  void initState() {
    super.initState();
    _loadSlots();
  }

  String _dateForOffset(int offset) {
    final date = DateTime.now().add(Duration(days: offset));
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }

  Future<void> _loadSlots() async {
    setState(() {
      _loadingSlots = true;
      _slotError = null;
      _selectedTime = '';
    });
    try {
      final slots = await _service.getDoctorSlots(
        widget.doctor.id,
        _dateForOffset(_selectedDate),
      );
      if (!mounted) return;
      final availableSlots = slots.where((slot) => slot.available).toList();
      setState(() {
        _slots = slots;
        _selectedTime = availableSlots.isEmpty ? '' : availableSlots.first.time;
        _loadingSlots = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _slotError = error.toString().replaceFirst('Exception: ', '');
        _loadingSlots = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    return Scaffold(
      appBar: AppBar(title: const Text('ডাক্তার ও বুকিং / Doctor & booking')),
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
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  const CircleAvatar(
                    radius: 30,
                    backgroundColor: AppColors.primaryLight,
                    child:
                        Icon(Icons.person, color: AppColors.primary, size: 32),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(widget.doctor.name,
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 16)),
                        Text(widget.doctor.specialty,
                            style: const TextStyle(color: AppColors.primary)),
                        Text(widget.doctor.hospital,
                            style: const TextStyle(
                                color: AppColors.textSecondary, fontSize: 12)),
                        const SizedBox(height: 4),
                        Text(
                          '${widget.doctor.experienceYears} বছর · '
                          '${widget.doctor.distanceKm} km · '
                          '★ ${widget.doctor.rating}',
                          style: const TextStyle(
                              color: AppColors.textSecondary, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  Text('৳${widget.doctor.fee}',
                      style: const TextStyle(
                          color: AppColors.primary,
                          fontWeight: FontWeight.bold)),
                ],
              ),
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
                  onSelected: (_) {
                    setState(() => _selectedDate = index);
                    _loadSlots();
                  },
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          const Text('সময়', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          if (_loadingSlots)
            const Padding(
              padding: EdgeInsets.all(12),
              child: LinearProgressIndicator(),
            )
          else if (_slotError != null)
            ListTile(
              title: Text(_slotError!),
              trailing: TextButton(
                onPressed: _loadSlots,
                child: const Text('Retry'),
              ),
            )
          else
            Wrap(
              spacing: 8,
              children: _slots.map((slot) {
                return ChoiceChip(
                  key: ValueKey('doctor-slot-${slot.time}'),
                  label: Text(slot.time),
                  selected: _selectedTime == slot.time,
                  onSelected: slot.available
                      ? (_) => setState(() => _selectedTime = slot.time)
                      : null,
                );
              }).toList(),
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
            onPressed: _booking ||
                    _loadingSlots ||
                    _selectedTime.isEmpty ||
                    _slotError != null
                ? null
                : () async {
                    setState(() => _booking = true);
                    try {
                      final date = _dateForOffset(_selectedDate);
                      final appointment = await _service.createAppointment(
                        doctorId: widget.doctor.id,
                        date: date,
                        time: _selectedTime,
                        consultationType: _consultationType,
                      );
                      if (!context.mounted) return;
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => PaymentCheckoutScreen(
                            targetType: 'appointment',
                            targetId: appointment.id,
                            amount: appointment.fee.toDouble(),
                            title: appointment.doctorName,
                            service: widget.paymentService,
                          ),
                        ),
                      );
                    } catch (error) {
                      if (!context.mounted) return;
                      final message = error is DioException &&
                              error.response?.statusCode == 409
                          ? 'এই সময়টি ইতিমধ্যে বুক হয়েছে / Slot just booked'
                          : 'বুকিং সম্পন্ন হয়নি / Booking failed: $error';
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(message)),
                      );
                      await _loadSlots();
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

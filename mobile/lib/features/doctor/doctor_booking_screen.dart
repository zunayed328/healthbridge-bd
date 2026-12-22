import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../../core/services/demo_service.dart';
import '../../core/services/payment_service.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/widgets/glass_components.dart';
import '../../shared/widgets/responsive_layout.dart';
import '../payments/payment_checkout_screen.dart';
import '../../shared/localization/tr.dart';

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
    final theme = Theme.of(context);
    final now = DateTime.now();

    return Scaffold(
      appBar: AppBar(
        leading: const HealthBridgeBackButton(),
        title: Text(tr('ডাক্তার ও বুকিং', 'Doctor & booking')),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1020),
              child: ElevatedButton(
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
                                title: serverText(appointment.doctorName),
                                service: widget.paymentService,
                              ),
                            ),
                          );
                        } catch (error) {
                          if (!context.mounted) return;
                          final message = error is DioException &&
                                  error.response?.statusCode == 409
                              ? tr('এই সময়টি ইতিমধ্যে বুক হয়েছে', 'This time has just been booked')
                              : tr('বুকিং সম্পন্ন হয়নি। আবার চেষ্টা করুন।', 'Booking failed. Please try again.');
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
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(tr('বুকিং করুন', 'Book now')),
              ),
            ),
          ),
        ),
      ),
      body: ResponsivePageContainer(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            LiquidWaveHeader(
              borderRadius: 22,
              padding: const EdgeInsets.all(16),
              child: GlassCard(
                padding: const EdgeInsets.all(14),
                borderRadius: 18,
                tintColor: Colors.white.withValues(alpha: 0.16),
                borderColor: Colors.white.withValues(alpha: 0.35),
                shadows: const [],
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 28,
                      backgroundColor: Colors.white.withValues(alpha: 0.22),
                      child: const Icon(
                        Icons.person_rounded,
                        color: Colors.white,
                        size: 30,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            serverText(widget.doctor.name),
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            serverText(widget.doctor.specialty),
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: Colors.white.withValues(alpha: 0.90),
                            ),
                          ),
                          Text(
                            serverText(widget.doctor.hospital),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: Colors.white.withValues(alpha: 0.85),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              if (widget.doctor.isVerified)
                                StatusPillBadge.verified(
                                  label: tr('পর্যালোচিত', 'Reviewed'),
                                compact: true,
                                foregroundColor: Colors.white,
                                backgroundColor: const Color(0x2EFFFFFF),
                                borderColor: const Color(0x59FFFFFF),
                                ),
                              StatusPillBadge.inStock(
                                label: [
                                  tr('${widget.doctor.experienceYears} বছরের অভিজ্ঞতা', '${widget.doctor.experienceYears} yrs experience'),
                                  if (widget.doctor.rating != null)
                                    '★ ${widget.doctor.rating}',
                                ].join(' · '),
                                compact: true,
                                foregroundColor: Colors.white,
                                backgroundColor: const Color(0x2EFFFFFF),
                                borderColor: const Color(0x59FFFFFF),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '৳${widget.doctor.fee}',
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            GlassCard(
              padding: const EdgeInsets.all(16),
              borderRadius: 20,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr('তারিখ নির্বাচন', 'Choose a date'),
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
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
                          labelPadding:
                              const EdgeInsets.symmetric(horizontal: 8),
                          selectedColor: AppColors.tealTintOn(context),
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
                  const SizedBox(height: 14),
                  Text(
                    tr('সময়', 'Time'),
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (_loadingSlots)
                    const Padding(
                      padding: EdgeInsets.all(12),
                      child: LinearProgressIndicator(),
                    )
                  else if (_slotError != null)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(_slotError!),
                      trailing: TextButton(
                        onPressed: _loadSlots,
                        child: Text(tr('আবার চেষ্টা করুন', 'Retry')),
                      ),
                    )
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: _slots.map((slot) {
                        return ChoiceChip(
                          key: ValueKey('doctor-slot-${slot.time}'),
                          selectedColor: AppColors.tealTintOn(context),
                          label: Text(slot.time),
                          selected: _selectedTime == slot.time,
                          onSelected: slot.available
                              ? (_) =>
                                  setState(() => _selectedTime = slot.time)
                              : null,
                        );
                      }).toList(),
                    ),
                  const SizedBox(height: 14),
                  Text(
                    tr('পরামর্শের ধরন', 'Consultation type'),
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SegmentedButton<String>(
                    segments: [
                      ButtonSegment(value: 'ভিডিও', label: Text(tr('ভিডিও', 'Video'))),
                      ButtonSegment(value: 'ক্লিনিক', label: Text(tr('ক্লিনিক', 'Clinic'))),
                    ],
                    selected: {_consultationType},
                    onSelectionChanged: (value) =>
                        setState(() => _consultationType = value.first),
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

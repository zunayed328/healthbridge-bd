import 'package:flutter/material.dart';
import '../../shared/widgets/glass_components.dart';

import '../../core/services/demo_service.dart';
import '../../shared/theme/app_colors.dart';
import 'doctor_booking_screen.dart';
import '../../shared/localization/tr.dart';

class DoctorProfileScreen extends StatefulWidget {
  final DemoDoctor doctor;
  final DemoService? service;

  const DoctorProfileScreen({
    super.key,
    required this.doctor,
    this.service,
  });

  @override
  State<DoctorProfileScreen> createState() => _DoctorProfileScreenState();
}

class _DoctorProfileScreenState extends State<DoctorProfileScreen> {
  late final DemoService _service = widget.service ?? DemoService();
  late Future<Map<String, dynamic>> _reviews;

  @override
  void initState() {
    super.initState();
    _reviews = _service.getDoctorFeedback(widget.doctor.id);
  }

  @override
  Widget build(BuildContext context) {
    final doctor = widget.doctor;
    return Scaffold(
      appBar: AppBar(
        leading: const HealthBridgeBackButton(),
        title: Text(tr('ডাক্তারের প্রোফাইল', 'Doctor profile')),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              leading: const CircleAvatar(
                child: Icon(Icons.person_outline),
              ),
              title: Text(serverText(doctor.name)),
              isThreeLine: true,
              subtitle: Text(
                [
                  serverText(doctor.specialty),
                  if (doctor.hospital.isNotEmpty) serverText(doctor.hospital),
                  '${tr('${doctor.experienceYears} বছরের অভিজ্ঞতা', '${doctor.experienceYears} years of experience')} · ৳${doctor.fee}',
                  if (doctor.isVerified)
                    tr('হেলথব্রিজ অ্যাডমিন তথ্য পর্যালোচনা করেছেন',
                        'Details reviewed by a HealthBridge admin'),
                ].join('\n'),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(tr('মতামত', 'Reviews'),
              style: Theme.of(context).textTheme.titleLarge),
          FutureBuilder<Map<String, dynamic>>(
            future: _reviews,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return Card(
                  child: ListTile(
                    title: Text(
                      tr('মতামত লোড করা যায়নি', 'Reviews could not be loaded'),
                    ),
                    trailing: IconButton(
                      onPressed: () => setState(
                        () => _reviews =
                            _service.getDoctorFeedback(widget.doctor.id),
                      ),
                      icon: const Icon(Icons.refresh),
                    ),
                  ),
                );
              }
              final data = snapshot.data ?? const <String, dynamic>{};
              final reviews = (data['reviews'] as List<dynamic>? ?? [])
                  .whereType<Map<String, dynamic>>()
                  .toList();
              return Column(
                children: [
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.star, color: AppColors.warning),
                      title: Text(
                        data['average_rating'] == null
                            ? tr('এখনও রেটিং নেই', 'No ratings yet')
                            : '${data['average_rating']} / 5',
                      ),
                      subtitle: Text(tr('${data['count'] ?? 0}টি মতামত',
                          '${data['count'] ?? 0} reviews')),
                    ),
                  ),
                  if (reviews.isEmpty)
                    Card(
                      child: ListTile(
                          title: Text(tr('এখনও কোনো মতামত লেখা হয়নি।',
                              'No written reviews yet.'))),
                    ),
                  for (final review in reviews)
                    Card(
                      child: ListTile(
                        leading: const Icon(Icons.star_outline),
                        title: Text('${review['rating']} / 5'),
                        subtitle: Text(
                          review['comment']?.toString().isNotEmpty == true
                              ? review['comment'].toString()
                              : tr('কোনো মন্তব্য নেই।', 'No written comment.'),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => DoctorBookingScreen(
                  doctor: doctor,
                  service: _service,
                ),
              ),
            ),
            child: Text(tr('অ্যাপয়েন্টমেন্ট বুক করুন', 'Book appointment')),
          ),
        ],
      ),
    );
  }
}

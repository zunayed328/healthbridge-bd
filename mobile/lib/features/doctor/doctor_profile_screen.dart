import 'package:flutter/material.dart';
import '../../shared/widgets/glass_components.dart';

import '../../core/services/demo_service.dart';
import '../../shared/theme/app_colors.dart';
import 'doctor_booking_screen.dart';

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
        title: const Text('Doctor profile'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              leading: const CircleAvatar(
                child: Icon(Icons.person_outline),
              ),
              title: Text(doctor.name),
              subtitle: Text(
                '${doctor.specialty} · ${doctor.hospital}\n'
                'Sample data · DEMO',
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text('Reviews', style: Theme.of(context).textTheme.titleLarge),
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
                      'Reviews could not be loaded: ${snapshot.error}',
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
                            ? 'No ratings yet'
                            : '${data['average_rating']} / 5',
                      ),
                      subtitle:
                          Text('${data['count'] ?? 0} reviews · Sample data'),
                    ),
                  ),
                  if (reviews.isEmpty)
                    const Card(
                      child: ListTile(title: Text('No written reviews yet.')),
                    ),
                  for (final review in reviews)
                    Card(
                      child: ListTile(
                        leading: const Icon(Icons.star_outline),
                        title: Text('${review['rating']} / 5'),
                        subtitle: Text(
                          review['comment']?.toString().isNotEmpty == true
                              ? review['comment'].toString()
                              : 'No written comment.',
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
            child: const Text('Book appointment'),
          ),
        ],
      ),
    );
  }
}

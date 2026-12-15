import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/services/clinical_service.dart';
import '../../core/services/location_service.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/widgets/glass_components.dart';
import '../../shared/widgets/responsive_layout.dart';
import '../reminders/medicine_reminder_screen.dart';

class PrescriptionsScreen extends StatefulWidget {
  final ClinicalService? service;
  final LocationService? locationService;

  const PrescriptionsScreen({
    super.key,
    this.service,
    this.locationService,
  });

  @override
  State<PrescriptionsScreen> createState() => _PrescriptionsScreenState();
}

class _PrescriptionsScreenState extends State<PrescriptionsScreen> {
  late final _service = widget.service ?? ClinicalService();
  List<Map<String, dynamic>> _prescriptions = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rows = await _service.getMyPrescriptions();
      if (!mounted) return;
      setState(() => _prescriptions = rows);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = 'Could not load prescriptions: $error');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _findStock(Map<String, dynamic> prescription) async {
    final location =
        await (widget.locationService ?? LocationService()).getUserLocation();
    if (!mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PrescriptionStockScreen(
          service: _service,
          prescriptionId: prescription['id'].toString(),
          latitude: location.latitude,
          longitude: location.longitude,
          locationLabel: location.label,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          leading: const HealthBridgeBackButton(),
          title: const Text('ই-প্রেসক্রিপশন / E-Prescriptions'),
          actions: [
            IconButton(
              tooltip: 'ওষুধের রিমাইন্ডার / Medicine reminders',
              icon: const Icon(Icons.alarm_outlined),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const MedicineReminderScreen(),
                ),
              ),
            ),
            IconButton(
              onPressed: _load,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        body: ResponsivePageContainer(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: GlassCard(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(_error!, textAlign: TextAlign.center),
                              const SizedBox(height: 8),
                              TextButton(
                                onPressed: _load,
                                child: const Text('Retry'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                  : _prescriptions.isEmpty
                      ? const Center(
                          child: GlassCard(
                            padding: EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 20,
                            ),
                            child: Text('No prescriptions yet'),
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(14),
                          itemCount: _prescriptions.length,
                          itemBuilder: (context, index) {
                            final prescription = _prescriptions[index];
                            final items =
                                prescription['items'] as List<dynamic>? ?? [];
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: GlassCard(
                                padding: EdgeInsets.zero,
                                borderRadius: 20,
                                child: ExpansionTile(
                                  leading: Container(
                                    width: 40,
                                    height: 40,
                                    decoration: BoxDecoration(
                                      color: AppColors.primaryTealLight,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: const Icon(
                                      Icons.medical_information_outlined,
                                      color: AppColors.primaryTeal,
                                    ),
                                  ),
                                  title: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          prescription['prescription_number']
                                                  ?.toString() ??
                                              'E-Prescription',
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleSmall
                                              ?.copyWith(
                                                fontWeight: FontWeight.w700,
                                              ),
                                        ),
                                      ),
                                      const StatusPillBadge.verified(
                                        compact: true,
                                      ),
                                    ],
                                  ),
                                  subtitle: Text(
                                    'Doctor: ${prescription['doctor_name'] ?? 'Not listed'}',
                                  ),
                                  children: [
                                    for (final rawItem in items)
                                      ListTile(
                                        leading: const Icon(
                                          Icons.medication_rounded,
                                          color: AppColors.primaryTeal,
                                        ),
                                        title: Text(
                                          rawItem['brand_name']?.toString() ??
                                              '',
                                        ),
                                        subtitle: Text(
                                          '${rawItem['generic_name'] ?? ''}\n'
                                          '${rawItem['dosage_schedule'] ?? ''} · '
                                          '${rawItem['duration_days'] ?? ''} days',
                                        ),
                                      ),
                                    if (prescription['advice'] != null)
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 16,
                                          vertical: 6,
                                        ),
                                        child: GlassNotificationBanner.info(
                                          message:
                                              'Advice: ${prescription['advice']}',
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 8,
                                          ),
                                        ),
                                      ),
                                    Padding(
                                      padding: const EdgeInsets.all(14),
                                      child: SizedBox(
                                        width: double.infinity,
                                        child: FilledButton.icon(
                                          onPressed: () =>
                                              _findStock(prescription),
                                          icon: const Icon(Icons.local_pharmacy),
                                          label: const Text(
                                            'Order All Prescribed Medicines · Find nearby stock',
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
        ),
      );
}

class PrescriptionStockScreen extends StatefulWidget {
  final ClinicalService service;
  final String prescriptionId;
  final double latitude;
  final double longitude;
  final String locationLabel;

  const PrescriptionStockScreen({
    super.key,
    required this.service,
    required this.prescriptionId,
    required this.latitude,
    required this.longitude,
    required this.locationLabel,
  });

  @override
  State<PrescriptionStockScreen> createState() =>
      _PrescriptionStockScreenState();
}

class _PrescriptionStockScreenState extends State<PrescriptionStockScreen> {
  Map<String, dynamic>? _data;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await widget.service.getNearbyPrescriptionStock(
        prescriptionId: widget.prescriptionId,
        latitude: widget.latitude,
        longitude: widget.longitude,
      );
      if (!mounted) return;
      setState(() => _data = data);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = 'Could not load nearby stock: $error');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _call(String? phone) async {
    if (phone == null || phone.isEmpty) return;
    await launchUrl(Uri(scheme: 'tel', path: phone));
  }

  @override
  Widget build(BuildContext context) {
    final medicines = _data?['medicines'] as List<dynamic>? ?? [];
    return Scaffold(
      appBar: AppBar(
        leading: const HealthBridgeBackButton(),
        title: const Text('নিকটস্থ স্টক / Nearby stock'),
        actions: [
          IconButton(
            onPressed: _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: ResponsivePageContainer(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(child: Text(_error!))
                : ListView(
                    padding: const EdgeInsets.all(14),
                    children: [
                      GlassNotificationBanner.warning(
                        icon: Icons.location_on_outlined,
                        title: widget.locationLabel,
                        message: _data?['data_label']?.toString() ?? '',
                      ),
                      const SizedBox(height: 12),
                      for (final rawMedicine in medicines)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: GlassCard(
                            padding: EdgeInsets.zero,
                            borderRadius: 18,
                            child: ExpansionTile(
                              title: Text(
                                rawMedicine['brand_name']?.toString() ?? '',
                              ),
                              subtitle: Text(
                                rawMedicine['generic_name']?.toString() ?? '',
                              ),
                              children: [
                                for (final rawPharmacy
                                    in (rawMedicine['nearby_pharmacies']
                                            as List<dynamic>? ??
                                        []))
                                  ListTile(
                                    leading: const Icon(
                                      Icons.local_pharmacy_outlined,
                                      color: AppColors.emeraldAccent,
                                    ),
                                    title: Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            rawPharmacy['pharmacy_name']
                                                    ?.toString() ??
                                                '',
                                          ),
                                        ),
                                        const StatusPillBadge.inStock(
                                          compact: true,
                                        ),
                                      ],
                                    ),
                                    subtitle: Text(
                                      '${rawPharmacy['distance_km']} km · '
                                      '${rawPharmacy['quantity']} available · '
                                      '৳${rawPharmacy['price'] ?? 'Ask pharmacy'}',
                                    ),
                                    trailing: IconButton(
                                      tooltip: 'Call pharmacy',
                                      onPressed: () => _call(
                                        rawPharmacy['phone']?.toString(),
                                      ),
                                      icon: const Icon(Icons.call_outlined),
                                    ),
                                  ),
                                if ((rawMedicine['nearby_pharmacies'] as List?)
                                        ?.isEmpty ??
                                    true)
                                  const ListTile(
                                    title: Text('No nearby in-stock listing'),
                                    subtitle: Text(
                                      'Availability can change; ask a pharmacist.',
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
      ),
    );
  }
}

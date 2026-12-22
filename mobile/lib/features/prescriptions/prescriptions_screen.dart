import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/services/clinical_service.dart';
import '../../core/services/location_service.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/widgets/glass_components.dart';
import '../../shared/widgets/responsive_layout.dart';
import '../reminders/medicine_reminder_screen.dart';
import '../sos/emergency_helpers.dart' show dayText;
import '../../shared/localization/tr.dart';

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
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _load();
    // A prescription written during the visit appears without a tap.
    _timer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (!mounted || _loading) return;
      if (ModalRoute.of(context)?.isCurrent ?? true) _load(quiet: true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load({bool quiet = false}) async {
    if (!quiet) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final rows = await _service.getMyPrescriptions();
      if (!mounted) return;
      setState(() {
        _prescriptions = rows;
        _error = null;
      });
    } catch (error) {
      if (!mounted || quiet) return;
      setState(() => _error = tr('প্রেসক্রিপশন লোড করা যায়নি', 'Could not load prescriptions'));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          leading: const HealthBridgeBackButton(),
          title: Text(tr('ই-প্রেসক্রিপশন', 'E-Prescriptions')),
          actions: [
            IconButton(
              tooltip: tr('ওষুধের রিমাইন্ডার', 'Medicine reminders'),
              icon: const Icon(Icons.alarm_outlined),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const MedicineReminderScreen(),
                ),
              ),
            ),
            IconButton(
              tooltip: tr('রিফ্রেশ', 'Refresh'),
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
                                child: Text(tr('আবার চেষ্টা করুন', 'Retry')),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                  : _prescriptions.isEmpty
                      ? Center(
                          child: GlassCard(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 20,
                            ),
                            child: Text(tr('এখনও কোনো প্রেসক্রিপশন নেই', 'No prescriptions yet')),
                          ),
                        )
                      : RefreshIndicator(
                          onRefresh: () => _load(quiet: true),
                          child: ListView.builder(
                          physics: const AlwaysScrollableScrollPhysics(),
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
                                child: ListTile(
                                  key: ValueKey(
                                    'prescription-${prescription['id']}',
                                  ),
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 8,
                                  ),
                                  leading: CircleAvatar(
                                    backgroundColor: AppColors.primaryTeal
                                        .withValues(alpha: 0.16),
                                    child: Icon(
                                      Icons.medical_information_outlined,
                                      color: AppColors.accentOn(context),
                                    ),
                                  ),
                                  title: Text(
                                    prescription['prescription_number']
                                            ?.toString() ??
                                        tr('ই-প্রেসক্রিপশন', 'E-Prescription'),
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.inkOn(context),
                                    ),
                                  ),
                                  subtitle: Text(
                                    [
                                      _doctorLine(prescription),
                                      tr(
                                        '${items.length}টি ওষুধ',
                                        items.length == 1
                                            ? '1 medicine'
                                            : '${items.length} medicines',
                                      ),
                                      if (_day(prescription).isNotEmpty)
                                        _day(prescription),
                                    ].join(' · '),
                                    style: TextStyle(
                                      color: AppColors.mutedOn(context),
                                    ),
                                  ),
                                  trailing: const Icon(Icons.chevron_right),
                                  onTap: () => Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) => PrescriptionDetailScreen(
                                        prescription: prescription,
                                        onFindStock: () => openPrescriptionStock(
                                          context,
                                          _service,
                                          prescription,
                                          widget.locationService,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                          ),
                        ),
        ),
      );
}

/// Opens the pharmacies near the user that have these medicines.
Future<void> openPrescriptionStock(
  BuildContext context,
  ClinicalService service,
  Map<String, dynamic> prescription, [
  LocationService? locationService,
]) async {
  final location = await (locationService ?? LocationService()).getUserLocation();
  if (!context.mounted) return;
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => PrescriptionStockScreen(
        service: service,
        prescriptionId: prescription['id'].toString(),
        latitude: location.latitude,
        longitude: location.longitude,
        locationLabel: location.label,
      ),
    ),
  );
}

String _doctorLine(Map<String, dynamic> prescription) {
  final name = serverText(prescription['doctor_name']);
  return tr(
    'ডাক্তার: ${name.isEmpty ? 'উল্লেখ নেই' : name}',
    'Doctor: ${name.isEmpty ? 'Not listed' : name}',
  );
}

String _day(Map<String, dynamic> prescription) =>
    dayText(prescription['created_at']);

/// Everything the doctor wrote on one prescription.
class PrescriptionDetailScreen extends StatelessWidget {
  final Map<String, dynamic> prescription;
  final VoidCallback onFindStock;

  const PrescriptionDetailScreen({
    super.key,
    required this.prescription,
    required this.onFindStock,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final items = (prescription['items'] as List? ?? []).whereType<Map>();
    // Older versions saved this booking text when the doctor wrote nothing.
    final diagnosis = prescription['diagnosis'] == 'Booked in the app'
        ? ''
        : writtenText(prescription['diagnosis']);
    final advice = writtenText(prescription['advice']);
    final day = _day(prescription);
    return Scaffold(
      appBar: AppBar(
        leading: const HealthBridgeBackButton(),
        title: Text(tr('প্রেসক্রিপশনের বিবরণ', 'Prescription details')),
      ),
      body: ResponsivePageContainer(
        maxWidth: 760,
        child: ListView(
          key: const ValueKey('prescription-detail'),
          padding: const EdgeInsets.all(16),
          children: [
            GlassCard(
              padding: const EdgeInsets.all(16),
              borderRadius: 18,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    prescription['prescription_number']?.toString() ??
                        tr('ই-প্রেসক্রিপশন', 'E-Prescription'),
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.inkOn(context),
                    ),
                  ),
                  const SizedBox(height: 6),
                  _line(
                    context,
                    Icons.person_outline_rounded,
                    _doctorLine(prescription),
                  ),
                  if (day.isNotEmpty)
                    _line(
                      context,
                      Icons.event_outlined,
                      tr('তারিখ: $day', 'Date: $day'),
                    ),
                  _line(
                    context,
                    Icons.assignment_outlined,
                    diagnosis.isEmpty
                        ? tr(
                            'রোগ নির্ণয়: ডাক্তার লেখেননি',
                            'Diagnosis: not written by the doctor',
                          )
                        : tr('রোগ নির্ণয়: $diagnosis', 'Diagnosis: $diagnosis'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              tr('ওষুধ', 'Medicines'),
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            for (final item in items)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _medicine(context, item),
              ),
            if (advice.isNotEmpty) ...[
              const SizedBox(height: 4),
              GlassNotificationBanner.info(
                title: tr('পরামর্শ', 'Advice'),
                message: advice,
              ),
            ],
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onFindStock,
              icon: const Icon(Icons.local_pharmacy),
              label: Text(
                tr('কাছের ফার্মেসিতে খুঁজুন', 'Find in nearby pharmacies'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _line(BuildContext context, IconData icon, String text) => Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 18, color: AppColors.mutedOn(context)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                text,
                style: TextStyle(color: AppColors.inkOn(context)),
              ),
            ),
          ],
        ),
      );

  /// Spells out 1+0+1, which not every patient can read.
  static String _timesOfDay(String schedule) {
    final parts = schedule.split('+');
    if (parts.length != 3) return '';
    return tr(
      ' (সকাল ${parts[0]}, দুপুর ${parts[1]}, রাত ${parts[2]})',
      ' (morning ${parts[0]}, noon ${parts[1]}, night ${parts[2]})',
    );
  }

  Widget _medicine(BuildContext context, Map item) {
    final days = item['duration_days'];
    // Tablet, syrup or suppository: the name alone does not tell.
    final generic = [
      item['generic_name']?.toString() ?? '',
      serverText(item['dosage_form']),
    ].where((part) => part.isNotEmpty).join(' · ');
    final schedule = writtenText(item['dosage_schedule']);
    final instructions = writtenText(item['instructions']);
    return GlassCard(
      padding: const EdgeInsets.all(14),
      borderRadius: 16,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.medication_rounded, color: AppColors.accentOn(context)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item['brand_name']?.toString() ?? tr('ওষুধ', 'Medicine'),
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.inkOn(context),
                  ),
                ),
                if (generic.isNotEmpty)
                  Text(
                    generic,
                    style: TextStyle(color: AppColors.mutedOn(context)),
                  ),
                const SizedBox(height: 6),
                if (schedule.isNotEmpty)
                  Text(
                    tr(
                      'ডোজ: $schedule${_timesOfDay(schedule)}',
                      'Dosage: $schedule${_timesOfDay(schedule)}',
                    ),
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: AppColors.accentOn(context),
                    ),
                  ),
                if (days != null)
                  Text(
                    tr(
                      'কত দিন: $days দিন',
                      days == 1 ? 'Duration: 1 day' : 'Duration: $days days',
                    ),
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: AppColors.accentOn(context),
                    ),
                  ),
                if (instructions.isNotEmpty)
                  Text(
                    tr('নির্দেশনা: $instructions', 'Instructions: $instructions'),
                    style: TextStyle(color: AppColors.inkOn(context)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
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
      setState(() => _error = tr('কাছের স্টক লোড করা যায়নি', 'Could not load nearby stock'));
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
        title: Text(tr('নিকটস্থ স্টক', 'Nearby stock')),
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
                        message: tr(
                          'মজুত বদলাতে পারে; যাওয়ার আগে ফোন করে নিন।',
                          'Stock can change; call before you go.',
                        ),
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
                                            serverText(
                                              rawPharmacy['pharmacy_name'],
                                            ),
                                          ),
                                        ),
                                        const StatusPillBadge.inStock(
                                          compact: true,
                                        ),
                                      ],
                                    ),
                                    subtitle: Text(
                                      tr('${rawPharmacy['distance_km']} কিমি · ${rawPharmacy['quantity']}টি আছে · ৳${rawPharmacy['price'] ?? 'ফার্মেসিতে জানুন'}', '${rawPharmacy['distance_km']} km · ${rawPharmacy['quantity']} available · ৳${rawPharmacy['price'] ?? 'Ask pharmacy'}'),
                                    ),
                                    trailing: IconButton(
                                      tooltip: tr('ফার্মেসিতে কল করুন', 'Call pharmacy'),
                                      onPressed: () => _call(
                                        rawPharmacy['phone']?.toString(),
                                      ),
                                      icon: const Icon(Icons.call_outlined),
                                    ),
                                  ),
                                if ((rawMedicine['nearby_pharmacies'] as List?)
                                        ?.isEmpty ??
                                    true)
                                  ListTile(
                                    title: Text(tr('কাছাকাছি কোথাও স্টকে নেই', 'No nearby in-stock listing')),
                                    subtitle: Text(
                                      tr('স্টক বদলাতে পারে; ফার্মাসিস্টকে জিজ্ঞাসা করুন।', 'Availability can change; ask a pharmacist.'),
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

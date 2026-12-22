import 'package:flutter/material.dart';

import '../../core/services/clinical_service.dart';
import '../../core/services/demo_service.dart';
import '../../shared/localization/app_strings.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/widgets/glass_components.dart';
import '../../shared/widgets/responsive_layout.dart';
import '../../shared/localization/tr.dart';

class MyActivityScreen extends StatefulWidget {
  final DemoService? demoService;
  final ClinicalService? clinicalService;

  const MyActivityScreen({
    super.key,
    this.demoService,
    this.clinicalService,
  });

  @override
  State<MyActivityScreen> createState() => _MyActivityScreenState();
}

class _MyActivityScreenState extends State<MyActivityScreen>
    with SingleTickerProviderStateMixin {
  late final _tabs = TabController(length: 3, vsync: this);
  late final _demo = widget.demoService ?? DemoService();
  late final _clinical = widget.clinicalService ?? ClinicalService();
  List<DemoAppointment> _appointments = [];
  List<Map<String, dynamic>> _prescriptions = [];
  List<Map<String, dynamic>> _orders = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    DemoService.orderRevision.addListener(_onRevisionChanged);
    DemoService.recordRevision.addListener(_onRevisionChanged);
    _load();
  }

  void _onRevisionChanged() {
    if (mounted) _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    var failures = 0;
    Object? lastError;

    Future<List<DemoAppointment>> loadAppointments() async {
      try {
        return await _demo.getAppointments();
      } catch (error) {
        failures++;
        lastError = error;
        return _appointments;
      }
    }

    Future<List<Map<String, dynamic>>> loadPrescriptions() async {
      try {
        return await _clinical.getMyPrescriptions();
      } catch (error) {
        failures++;
        lastError = error;
        return _prescriptions;
      }
    }

    Future<List<Map<String, dynamic>>> loadOrders() async {
      try {
        return await _demo.getOrders();
      } catch (error) {
        failures++;
        lastError = error;
        return _orders;
      }
    }

    final appointmentsFuture = loadAppointments();
    final prescriptionsFuture = loadPrescriptions();
    final ordersFuture = loadOrders();
    final appointments = await appointmentsFuture;
    final prescriptions = await prescriptionsFuture;
    final orders = await ordersFuture;

    if (!mounted) return;
    setState(() {
      _appointments = appointments;
      _prescriptions = prescriptions;
      _orders = orders;
      _error = failures == 3 ? lastError?.toString() : null;
      _loading = false;
    });
  }

  @override
  void dispose() {
    DemoService.orderRevision.removeListener(_onRevisionChanged);
    DemoService.recordRevision.removeListener(_onRevisionChanged);
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: const HealthBridgeBackButton(),
        title: Text(AppStrings.text(context, 'activity.title')),
        actions: [
          IconButton(
            tooltip: tr('রিফ্রেশ', 'Refresh'),
            onPressed: _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
        bottom: TabBar(
          controller: _tabs,
          isScrollable: true,
          indicatorColor: AppColors.primaryTeal,
          labelColor: AppColors.primaryTeal,
          tabs: [
            Tab(text: AppStrings.text(context, 'activity.appointments')),
            Tab(text: AppStrings.text(context, 'activity.prescriptions')),
            Tab(text: AppStrings.text(context, 'activity.orders')),
          ],
        ),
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
                : TabBarView(
                    controller: _tabs,
                    children: [
                      _appointmentList(),
                      _prescriptionList(),
                      _orderList(),
                    ],
                  ),
      ),
    );
  }

  Widget _appointmentList() {
    final theme = Theme.of(context);
    if (_appointments.isEmpty) return _empty();
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(14),
      itemCount: _appointments.length,
      itemBuilder: (context, index) {
        final item = _appointments[index];
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: GlassCard(
            padding: const EdgeInsets.all(14),
            borderRadius: 18,
            onTap: () => _showReceipt(
              title: serverText(item.doctorName),
              status: statusText(item.status),
              rows: {
                tr('তারিখ', 'Date'): item.date,
                tr('সময়', 'Time'): item.time,
                tr('বিশেষত্ব', 'Specialty'): serverText(item.specialty),
                tr('পরামর্শের ধরন', 'Consultation'): serverText(item.consultationType),
                tr('ফি', 'Fee'): '৳${item.fee}',
                tr('অবস্থা', 'Status'): statusText(item.status),
                tr('পেমেন্ট', 'Payment'): statusText(item.paymentStatus),
              },
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: AppColors.tealTintOn(context),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(
                    Icons.event_note_outlined,
                    color: AppColors.accentOn(context),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        serverText(item.doctorName),
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${item.date} · ${item.time}\n'
                        '${serverText(item.consultationType)} · ৳${item.fee}',
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          StatusPillBadge.fromStatus(
                            item.status,
                            label: statusText(item.status),
                            compact: true,
                          ),
                          StatusPillBadge.fromStatus(
                            item.paymentStatus,
                            compact: true,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.receipt_long_outlined,
                  color: AppColors.accentOn(context),
                ),
              ],
            ),
          ),
        );
      },
      ),
    );
  }

  Widget _prescriptionList() {
    final theme = Theme.of(context);
    if (_prescriptions.isEmpty) return _empty();
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(14),
      itemCount: _prescriptions.length,
      itemBuilder: (context, index) {
        final item = _prescriptions[index];
        final medicines = item['items'] as List<dynamic>? ?? [];
        final number =
            item['prescription_number']?.toString() ?? 'E-Prescription';
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: GlassCard(
            padding: const EdgeInsets.all(14),
            borderRadius: 18,
            onTap: () => _showReceipt(
              title: number,
              status: tr('যাচাইকৃত', 'Verified'),
              rows: {
                tr('ডাক্তার', 'Doctor'): serverText(item['doctor_name']?.toString() ?? tr('উল্লেখ নেই', 'Not listed')),
                tr('তারিখ', 'Date'): item['created_at']?.toString() ?? tr('উল্লেখ নেই', 'Not listed'),
                tr('ওষুধ', 'Medicines'): medicines
                    .map((medicine) => '${medicine['brand_name'] ?? ''} · '
                        '${medicine['dosage_schedule'] ?? ''}')
                    .join('\n'),
                tr('পরামর্শ', 'Advice'): item['advice']?.toString() ?? '—',
              },
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: AppColors.emeraldSoft,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(
                    Icons.medical_information_outlined,
                    color: AppColors.accentOn(context),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        number,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${serverText(item['doctor_name'] ?? tr('ডাক্তার', 'Doctor'))} · '
                        '${medicines.length} medicine(s)\n'
                        '${item['created_at'] ?? ''}',
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 8),
                      const StatusPillBadge.verified(compact: true),
                    ],
                  ),
                ),
                Icon(
                  Icons.receipt_long_outlined,
                  color: AppColors.accentOn(context),
                ),
              ],
            ),
          ),
        );
      },
      ),
    );
  }

  Widget _orderList() {
    final theme = Theme.of(context);
    if (_orders.isEmpty) return _empty();
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(14),
      itemCount: _orders.length,
      itemBuilder: (context, index) {
        final item = _orders[index];
        final medicines = item['items'] as List<dynamic>? ?? [];
        final orderStatus = item['status']?.toString() ?? '';
        final paymentStatus = item['payment_status']?.toString() ?? 'unpaid';

        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: GlassCard(
            padding: const EdgeInsets.all(14),
            borderRadius: 18,
            onTap: () => _showReceipt(
              title: tr('ফার্মেসি অর্ডার', 'Pharmacy order'),
              status: orderStatus.isEmpty ? tr('অপেক্ষমাণ', 'Pending') : orderStatus,
              rows: {
                tr('অর্ডার আইডি', 'Order ID'): item['id']?.toString() ?? '',
                tr('আইটেম', 'Items'): medicines
                    .map((medicine) =>
                        '${medicine['name'] ?? medicine['brand_name'] ?? ''} ×'
                        '${medicine['quantity'] ?? 1}')
                    .join('\n'),
                tr('মোট', 'Total'): '৳${item['total'] ?? 0}',
                tr('ডেলিভারির ধরন', 'Fulfillment'): item['delivery_method'] == 'pickup'
                    ? tr('ফার্মেসি থেকে সংগ্রহ', 'Store Pickup')
                    : tr('হোম ডেলিভারি', 'Home Delivery'),
                if (item['delivery_address'] != null)
                  tr('ঠিকানা', 'Address'): item['delivery_address'].toString(),
                tr('পেমেন্টের মাধ্যম', 'Payment method'): item['payment_method'] == 'cod'
                    ? tr('ডেলিভারি বা সংগ্রহের সময় নগদ', 'Cash on delivery / pickup')
                    : 'SSLCommerz',
                tr('পেমেন্টের অবস্থা', 'Payment status'): statusText(paymentStatus),
                tr('অর্ডারের অবস্থা', 'Order status'): statusText(orderStatus),
                tr('নোট', 'Notice'): item['notice'] != null
                    ? serverText(item['notice'])
                    : tr('স্যান্ডবক্স ডেমো, আসল টাকা নয়।', 'Sandbox - demo, no real money.'),
              },
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: AppColors.tealTintOn(context),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(
                    Icons.shopping_bag_outlined,
                    color: AppColors.accentOn(context),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tr('অর্ডার · ৳${item['total'] ?? 0}', 'Order · ৳${item['total'] ?? 0}'),
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${medicines.length} item(s) · '
                        '${item['created_at'] ?? ''}',
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          if (orderStatus.isNotEmpty)
                            StatusPillBadge.fromStatus(
                              orderStatus,
                              compact: true,
                            ),
                          StatusPillBadge.fromStatus(
                            paymentStatus,
                            compact: true,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.receipt_long_outlined,
                  color: AppColors.accentOn(context),
                ),
              ],
            ),
          ),
        );
      },
      ),
    );
  }

  Widget _empty() => Center(
        child: GlassCard(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          child: Text(
            tr('কোনো কার্যক্রম নেই', 'No activity yet'),
            style: TextStyle(color: AppColors.mutedOn(context)),
          ),
        ),
      );

  Future<void> _showReceipt({
    required String title,
    required Map<String, String> rows,
    String status = 'issued',
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        final theme = Theme.of(context);
        final isDark = theme.brightness == Brightness.dark;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkSurface : Colors.white,
                  borderRadius: BorderRadius.circular(26),
                  border: Border.all(
                    color: isDark
                        ? AppColors.glassBorderDark
                        : Colors.white.withValues(alpha: 0.7),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.slateInk.withValues(alpha: 0.18),
                      blurRadius: 32,
                      offset: const Offset(0, 14),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(26),
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        LiquidWaveHeader(
                          borderRadius: 0,
                          padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Center(
                                child: Container(
                                  width: 40,
                                  height: 4,
                                  margin: const EdgeInsets.only(bottom: 14),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.45),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                ),
                              ),
                              Row(
                                children: [
                                  Container(
                                    width: 38,
                                    height: 38,
                                    decoration: BoxDecoration(
                                      color:
                                          Colors.white.withValues(alpha: 0.20),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: const Icon(
                                      Icons.receipt_long_rounded,
                                      color: Colors.white,
                                      size: 20,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          AppStrings.text(
                                            context,
                                            'activity.receipt',
                                          ),
                                          style: theme.textTheme.titleLarge
                                              ?.copyWith(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        Text(
                                          title,
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                            color: Colors.white
                                                .withValues(alpha: 0.88),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  StatusPillBadge.fromStatus(
                                    status,
                                    compact: true,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (final entry in rows.entries)
                                Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 6),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      SizedBox(
                                        width: 120,
                                        child: Text(
                                          entry.key,
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                            color: isDark
                                                ? Colors.white60
                                                : AppColors.mutedOn(context),
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        child: Text(
                                          entry.value,
                                          style: theme.textTheme.bodyMedium
                                              ?.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

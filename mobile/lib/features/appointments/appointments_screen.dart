import 'package:flutter/material.dart';
import '../../core/services/demo_service.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/widgets/glass_components.dart';
import '../../shared/widgets/list_state.dart';
import '../../shared/widgets/responsive_layout.dart';
import '../../shared/localization/app_strings.dart';
import '../doctor/doctor_feedback_screen.dart';
import '../doctor/waiting_room_screen.dart';
import '../../shared/localization/tr.dart';

class AppointmentsScreen extends StatefulWidget {
  final DemoService? service;

  const AppointmentsScreen({super.key, this.service});

  @override
  State<AppointmentsScreen> createState() => _AppointmentsScreenState();
}

class _AppointmentsScreenState extends State<AppointmentsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  late final DemoService _service = widget.service ?? DemoService();
  List<DemoAppointment> _appointments = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this);
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final appointments = await _service.getAppointments();
      if (!mounted) return;
      setState(() => _appointments = appointments);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error =
          tr('অ্যাপয়েন্টমেন্ট লোড করা যায়নি', 'Could not load appointments'));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: const HealthBridgeBackButton(),
        title: Text(AppStrings.text(context, 'appointments.title')),
        bottom: TabBar(
          controller: _tabs,
          indicatorColor: AppColors.primaryTeal,
          labelColor: AppColors.primaryTeal,
          tabs: [
            Tab(text: AppStrings.text(context, 'appointments.upcoming')),
            Tab(text: AppStrings.text(context, 'appointments.completed')),
            Tab(text: AppStrings.text(context, 'appointments.cancelled')),
          ],
        ),
      ),
      body: ResponsivePageContainer(
        child: Column(
          children: [
            Expanded(
              child: _loading || _error != null
                  ? ListStateView(
                      loading: _loading,
                      error: _error,
                      isEmpty: false,
                      onRetry: _load,
                      emptyMessage: '',
                    )
                  : TabBarView(
                      controller: _tabs,
                      children: [
                        _buildList('upcoming'),
                        _buildList('completed'),
                        _buildList('cancelled'),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  StatusPillBadge _statusBadge(String status) {
    switch (status) {
      case 'upcoming':
        return StatusPillBadge.verified(
          label: tr('নিশ্চিত', 'Confirmed'),
          compact: true,
        );
      case 'completed':
        return StatusPillBadge.delivered(
          label: tr('সম্পন্ন', 'Completed'),
          compact: true,
        );
      case 'cancelled':
        return StatusPillBadge.emergency(
          label: tr('বাতিল', 'Cancelled'),
          compact: true,
        );
      default:
        return StatusPillBadge.fromStatus(status, compact: true);
    }
  }

  Widget _buildList(String status) {
    final theme = Theme.of(context);
    final appointments =
        _appointments.where((item) => item.status == status).toList();
    return ListStateView(
      loading: false,
      error: null,
      isEmpty: appointments.isEmpty,
      onRetry: _load,
      emptyMessage: AppStrings.text(context, 'appointments.none'),
      child: ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: appointments.length,
        itemBuilder: (_, index) {
          final item = appointments[index];
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: GlassCard(
              padding: const EdgeInsets.all(14),
              borderRadius: 18,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: AppColors.tealTintOn(context),
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: Icon(
                          Icons.medical_services_outlined,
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
                            Text(
                              serverText(item.specialty),
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: AppColors.accentOn(context),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${item.date} · ${item.time} · '
                              '${serverText(item.consultationType)} · ৳${item.fee}',
                              style: theme.textTheme.bodySmall,
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: [
                                _statusBadge(status),
                                StatusPillBadge.fromStatus(
                                  item.paymentStatus,
                                  label: tr(
                                      'পেমেন্ট: ${statusText(item.paymentStatus)}',
                                      'Payment: ${statusText(item.paymentStatus)}'),
                                  compact: true,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (status == 'upcoming')
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Wrap(
                        alignment: WrapAlignment.end,
                        spacing: 8,
                        children: [
                          FilledButton.icon(
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    WaitingRoomScreen(appointment: item),
                              ),
                            ),
                            icon: const Icon(Icons.video_call_outlined),
                            label: Text(AppStrings.text(
                              context,
                              'appointments.waiting_room',
                            )),
                          ),
                          OutlinedButton(
                            onPressed: () async {
                              try {
                                await _service.cancelAppointment(item.id);
                                await _load();
                              } catch (_) {
                                if (!mounted) return;
                                setState(
                                  () => _error = tr(
                                      'অ্যাপয়েন্টমেন্ট বাতিল করা যায়নি',
                                      'Could not cancel the appointment'),
                                );
                              }
                            },
                            child: Text(AppStrings.text(
                              context,
                              'appointments.cancel',
                            )),
                          ),
                        ],
                      ),
                    )
                  else if (status == 'completed')
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                DoctorFeedbackScreen(appointmentId: item.id),
                          ),
                        ),
                        child: Text(AppStrings.text(
                          context,
                          'appointments.feedback',
                        )),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

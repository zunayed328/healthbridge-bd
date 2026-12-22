import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/services/admin_service.dart';
import '../../core/utils/api_error_message.dart';
import '../../shared/localization/tr.dart';
import '../../shared/widgets/glass_components.dart';
import '../../shared/widgets/list_state.dart';
import '../../shared/widgets/responsive_layout.dart';
import '../sos/emergency_helpers.dart';

/// Every SOS alert and blood request, for oversight.
class AdminEmergencyScreen extends StatefulWidget {
  final AdminService? service;

  const AdminEmergencyScreen({super.key, this.service});

  @override
  State<AdminEmergencyScreen> createState() => _AdminEmergencyScreenState();
}

class _AdminEmergencyScreenState extends State<AdminEmergencyScreen> {
  late final AdminService _service = widget.service ?? AdminService();
  Timer? _timer;
  List<Map<String, dynamic>> _alerts = [];
  List<Map<String, dynamic>> _blood = [];
  bool _showBlood = false;
  bool _loading = true;
  String? _error;
  String? _resolvingId;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted && Visibility.of(context)) _load(quiet: true);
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
      final (alerts, blood) = await (
        _service.getSosAlerts(),
        _service.getBloodRequests(),
      ).wait;
      if (!mounted) return;
      setState(() {
        _alerts = alerts;
        _blood = blood;
        _error = null;
      });
    } catch (_) {
      // A missed refresh keeps the list that is already on the screen.
      if (!mounted || quiet) return;
      setState(
        () => _error = tr('তালিকা লোড করা যায়নি', 'Could not load the list'),
      );
    } finally {
      if (mounted && !quiet) setState(() => _loading = false);
    }
  }

  Future<void> _resolve(String id) async {
    final agreed = await confirmAction(
      context,
      title: tr('সমাধান হয়েছে?', 'Mark as resolved?'),
      message: tr(
        'সাহায্য পৌঁছেছে নিশ্চিত হলেই এটি করুন। এরপর অন্যরা আর এই SOS দেখবেন না।',
        'Do this only when you are sure that help arrived. Others will no longer see this SOS.',
      ),
      confirm: tr('সমাধান', 'Resolve'),
    );
    if (!agreed || !mounted) return;
    setState(() => _resolvingId = id);
    try {
      await _service.resolveSos(id);
      await _load(quiet: true);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ApiErrorMessage.clean(
              error,
              fallback: tr('সংরক্ষণ হয়নি', 'Not saved'),
            ),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _resolvingId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final active =
        _alerts.where((alert) => alert['status'] != 'resolved').length;
    final open = _blood.where((item) => item['status'] == 'open').length;
    final rows = _showBlood ? _blood : _alerts;
    return Scaffold(
      appBar: AppBar(
        leading: const HealthBridgeBackButton(),
        title: Text(tr('জরুরি মনিটর', 'SOS / Emergency Monitor')),
        actions: [
          IconButton(
            tooltip: tr('রিফ্রেশ', 'Refresh'),
            onPressed: _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: ResponsivePageContainer(
        maxWidth: 980,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  ChoiceChip(
                    key: const ValueKey('monitor-sos'),
                    label: Text(
                        tr('SOS · $active সক্রিয়', 'SOS · $active active')),
                    selected: !_showBlood,
                    onSelected: (_) => setState(() => _showBlood = false),
                  ),
                  ChoiceChip(
                    key: const ValueKey('monitor-blood'),
                    label: Text(
                      tr(
                        'রক্তের অনুরোধ · $open খোলা',
                        'Blood requests · $open open',
                      ),
                    ),
                    selected: _showBlood,
                    onSelected: (_) => setState(() => _showBlood = true),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListStateView(
                loading: _loading,
                error: _error,
                isEmpty: rows.isEmpty,
                onRetry: _load,
                emptyMessage: _showBlood
                    ? tr('কোনো রক্তের অনুরোধ নেই', 'No blood requests')
                    : tr('কোনো SOS নেই', 'No SOS alerts'),
                child: ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: rows.length,
                  itemBuilder: (_, index) => _showBlood
                      ? _bloodCard(rows[index])
                      : _sosCard(rows[index]),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _card({
    required String id,
    required String title,
    required Widget pill,
    required List<String> lines,
    required List<Widget> actions,
  }) =>
      Card(
        key: ValueKey('monitor-$id'),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                  pill,
                ],
              ),
              const SizedBox(height: 4),
              for (final line in lines)
                if (line.isNotEmpty) Text(line),
              if (actions.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(spacing: 8, runSpacing: 8, children: actions),
              ],
            ],
          ),
        ),
      );

  Widget _sosCard(Map<String, dynamic> alert) {
    final id = alert['id']?.toString() ?? '';
    final responder = alert['responder'];
    final responderPhone =
        responder is Map ? responder['phone']?.toString() ?? '' : '';
    final answered = respondedByText(alert);
    return _card(
      id: id,
      title: writtenText(alert['requester_name'] ?? tr('নাম নেই', 'No name')),
      pill: sosStatusPill(alert['status']),
      lines: [
        writtenText(alert['message'] ?? 'SOS'),
        timeAgo(alert['created_at']),
        if (alert['latitude'] is! num)
          tr('অবস্থান পাঠানো হয়নি', 'No location was sent'),
        if (answered != null)
          responderPhone.isEmpty ? answered : '$answered · $responderPhone',
      ],
      actions: [
        ...contactButtons(alert),
        if (alert['status'] != 'resolved')
          FilledButton.icon(
            key: ValueKey('resolve-$id'),
            onPressed: _resolvingId == null ? () => _resolve(id) : null,
            icon: const Icon(Icons.check_rounded, size: 18),
            label: Text(tr('সমাধান', 'Resolve')),
          ),
      ],
    );
  }

  Widget _bloodCard(Map<String, dynamic> item) => _card(
        id: item['id']?.toString() ?? '',
        title: '${item['blood_group']} · ${statusText(item['urgency'])}',
        pill: bloodStatusPill(item['status']),
        lines: [
          [item['hospital'], item['location']]
              .map(writtenText)
              .where((part) => part.isNotEmpty)
              .join(' · '),
          tr(
            '${item['units_needed'] ?? 1} ব্যাগ · ${writtenText(item['requester_name'])}',
            '${item['units_needed'] ?? 1} bag(s) · ${writtenText(item['requester_name'])}',
          ),
          timeAgo(item['created_at']),
          if (item['donor_name'] != null)
            tr(
              'দাতা: ${writtenText(item['donor_name'])} · ${item['donor_phone'] ?? ''}',
              'Donor: ${writtenText(item['donor_name'])} · ${item['donor_phone'] ?? ''}',
            ),
        ],
        actions: contactButtons(item),
      );
}

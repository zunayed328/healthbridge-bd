import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/services/demo_service.dart';
import '../../core/services/location_service.dart';
import '../../core/utils/api_error_message.dart';
import '../../shared/localization/tr.dart';
import '../../shared/theme/app_colors.dart';
import 'emergency_helpers.dart';

/// Other people's active SOS alerts near this user, with a way to help.
class CommunitySosSection extends StatefulWidget {
  final DemoService service;
  final UserLocation? location;

  const CommunitySosSection({super.key, required this.service, this.location});

  @override
  State<CommunitySosSection> createState() => _CommunitySosSectionState();
}

class _CommunitySosSectionState extends State<CommunitySosSection> {
  Timer? _timer;
  List<Map<String, dynamic>> _alerts = [];
  bool _loading = true;
  bool _failed = false;
  String? _answeringId;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 15), (_) {
      // A tab that nobody looks at does not keep the server busy.
      if (mounted && Visibility.of(context)) _load();
    });
  }

  @override
  void didUpdateWidget(CommunitySosSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.location?.isSample != widget.location?.isSample) _load();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final location = widget.location;
    final isReal = location != null && !location.isSample;
    try {
      final alerts = await widget.service.getCommunitySos(
        latitude: isReal ? location.latitude : null,
        longitude: isReal ? location.longitude : null,
      );
      if (!mounted) return;
      setState(() {
        _alerts = alerts;
        _failed = false;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _failed = true;
        _loading = false;
      });
    }
  }

  Future<void> _respond(Map<String, dynamic> alert) async {
    final agreed = await confirmAction(
      context,
      title: tr('সাহায্য করবেন?', 'Can you help?'),
      message: tr(
        'আপনার নাম ও ফোন নম্বর ওই ব্যক্তি দেখতে পাবেন, আপনি তার ফোন ও অবস্থান পাবেন। প্রাণের ঝুঁকি থাকলে ৯৯৯-এ কল করুন।',
        'They will see your name and phone number, and you will get their phone and location. If a life is at risk, call 999.',
      ),
      confirm: tr('সাড়া দিন', 'Respond'),
    );
    if (!agreed || !mounted) return;
    setState(() => _answeringId = alert['id']?.toString());
    try {
      await widget.service.respondToSos(alert['id'].toString());
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              ApiErrorMessage.clean(
                error,
                fallback: tr('সাড়া পাঠানো যায়নি', 'Could not respond'),
              ),
            ),
          ),
        );
      }
    }
    await _load();
    if (mounted) setState(() => _answeringId = null);
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            tr('কাছের মানুষের জরুরি অনুরোধ', 'Community emergencies near you'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 6),
          if (_loading)
            const LinearProgressIndicator()
          else if (_failed && _alerts.isEmpty)
            Card(
              child: ListTile(
                title: Text(
                  tr('তালিকা লোড করা যায়নি', 'Could not load the list'),
                ),
                trailing: TextButton(
                  onPressed: _load,
                  child: Text(tr('আবার চেষ্টা', 'Retry')),
                ),
              ),
            )
          else if (_alerts.isEmpty)
            Card(
              child: ListTile(
                leading: const Icon(Icons.check_circle_outline),
                title: Text(
                  tr(
                    'এখন কাছে কারও জরুরি অনুরোধ নেই',
                    'Nobody nearby needs help right now',
                  ),
                ),
              ),
            ),
          for (final alert in _alerts) _card(alert),
        ],
      );

  Widget _card(Map<String, dynamic> alert) {
    final theme = Theme.of(context);
    final name = alert['requester_name']?.toString() ?? '';
    final helping = alert['is_responder'] == true;
    final answeredBy = respondedByText(alert);
    return Card(
      key: ValueKey('community-sos-${alert['id']}'),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    name.isEmpty
                        ? tr('একজন ব্যবহারকারী', 'A user')
                        : writtenText(name),
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                sosStatusPill(alert['status']),
              ],
            ),
            const SizedBox(height: 4),
            Text(writtenText(alert['message'] ?? 'SOS')),
            Text(
              [
                distanceText(alert['distance_km']),
                timeAgo(alert['created_at']),
              ].where((part) => part.isNotEmpty).join(' · '),
              style: theme.textTheme.bodySmall,
            ),
            if (helping)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  tr('আপনি সাহায্য করছেন', 'You are helping'),
                  style: TextStyle(
                    color: AppColors.accentOn(context),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              )
            else if (answeredBy != null)
              Text(answeredBy, style: theme.textTheme.bodySmall),
            if (helping || alert['can_respond'] == true) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (alert['can_respond'] == true)
                    FilledButton.icon(
                      onPressed:
                          _answeringId == null ? () => _respond(alert) : null,
                      icon: const Icon(Icons.volunteer_activism, size: 18),
                      label: Text(tr('সাড়া দিন', 'Respond')),
                    ),
                  ...contactButtons(alert),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

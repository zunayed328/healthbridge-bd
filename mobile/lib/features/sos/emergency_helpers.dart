import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/services/location_service.dart';
import '../../shared/localization/tr.dart';
import '../../shared/widgets/glass_components.dart';

/// "5 minutes ago", or the date when it is older than a day.
String timeAgo(Object? value) {
  final time = DateTime.tryParse(value?.toString() ?? '')?.toLocal();
  if (time == null) return '';
  final passed = DateTime.now().difference(time);
  if (passed.inMinutes < 1) return tr('এইমাত্র', 'Just now');
  if (passed.inHours < 1) {
    return tr('${passed.inMinutes} মিনিট আগে', '${passed.inMinutes} min ago');
  }
  if (passed.inDays < 1) {
    return tr('${passed.inHours} ঘণ্টা আগে', '${passed.inHours} h ago');
  }
  return dayText(value);
}

/// The local date as 2026-12-23.
String dayText(Object? value) {
  final time = DateTime.tryParse(value?.toString() ?? '')?.toLocal();
  return time == null ? '' : time.toString().substring(0, 10);
}

String roleText(Object? role) => switch (role?.toString()) {
      'doctor' => tr('ডাক্তার', 'Doctor'),
      'pharmacy' || 'pharmacy_owner' => tr('ফার্মেসি', 'Pharmacy'),
      'admin' => tr('অ্যাডমিন', 'Admin'),
      _ => tr('রোগী', 'Patient'),
    };

String distanceText(Object? distance) => distance is num
    ? tr(
        '${distance.toStringAsFixed(1)} কিমি দূরে',
        '${distance.toStringAsFixed(1)} km away',
      )
    : tr('দূরত্ব জানা নেই', 'Distance unknown');

/// Who answered an SOS, or null when nobody has yet.
String? respondedByText(Map<dynamic, dynamic> alert) {
  final responder = alert['responder'];
  if (responder is! Map || responder['name'] == null) return null;
  final name = writtenText(responder['name']);
  final role = roleText(responder['role']);
  return tr('$name ($role) সাড়া দিয়েছেন', 'Responded by $name ($role)');
}

Widget sosStatusPill(Object? status) => switch (status?.toString()) {
      'resolved' => StatusPillBadge(
          label: tr('সমাধান হয়েছে', 'Resolved'),
          type: StatusPillType.inStock,
          compact: true,
        ),
      'responding' => StatusPillBadge(
          label: tr('সাড়া মিলেছে', 'Responded'),
          type: StatusPillType.pending,
          compact: true,
        ),
      _ => StatusPillBadge(
          label: tr('সক্রিয়', 'Active'),
          type: StatusPillType.emergency,
          compact: true,
        ),
    };

Widget bloodStatusPill(Object? status) => switch (status?.toString()) {
      'fulfilled' => StatusPillBadge(
          label: tr('পূরণ হয়েছে', 'Fulfilled'),
          type: StatusPillType.inStock,
          compact: true,
        ),
      'accepted' => StatusPillBadge(
          label: tr('দাতা পাওয়া গেছে', 'Donor Found'),
          type: StatusPillType.pending,
          compact: true,
        ),
      _ => StatusPillBadge(
          label: tr('খোলা', 'Open'),
          type: StatusPillType.emergency,
          compact: true,
        ),
    };

/// Shows the number as well, for people who have to dial on another phone.
class CallButton extends StatelessWidget {
  final String phone;

  const CallButton({super.key, required this.phone});

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
        onPressed: () => launchUrl(Uri(scheme: 'tel', path: phone)),
        icon: const Icon(Icons.phone, size: 18),
        label: Text(tr('কল করুন · $phone', 'Call · $phone')),
      );
}

class PlaceButton extends StatelessWidget {
  final num latitude;
  final num longitude;

  const PlaceButton({
    super.key,
    required this.latitude,
    required this.longitude,
  });

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
        onPressed: () => launchUrl(
          Uri.parse(
            LocationService.googleMapsLink(
              UserLocation(
                latitude: latitude.toDouble(),
                longitude: longitude.toDouble(),
                isSample: false,
              ),
            ),
          ),
          mode: LaunchMode.externalApplication,
        ),
        icon: const Icon(Icons.map_outlined, size: 18),
        label: Text(tr('ম্যাপ', 'Map')),
      );
}

/// Call and map buttons for whatever contact details the server sent.
List<Widget> contactButtons(Map<dynamic, dynamic> alert) {
  final phone = alert['requester_phone']?.toString().trim() ?? '';
  final latitude = alert['latitude'];
  final longitude = alert['longitude'];
  return [
    if (phone.isNotEmpty) CallButton(phone: phone),
    if (latitude is num && longitude is num)
      PlaceButton(latitude: latitude, longitude: longitude),
  ];
}

Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String message,
  required String confirm,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(tr('বাতিল', 'Cancel')),
          ),
          FilledButton(
            key: const ValueKey('confirm-action'),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(confirm),
          ),
        ],
      ),
    ) ??
    false;

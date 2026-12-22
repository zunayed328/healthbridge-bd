import 'package:flutter/widgets.dart';

import 'app_locale_controller.dart';

bool get isBengaliApp => appLocaleController.languageCode == 'bn';

/// The Bengali or the English text, whichever language is selected.
String tr(String bn, String en) => isBengaliApp ? bn : en;

final _bengali = RegExp('[\u0980-\u09e5\u09f0-\u09f1]');
final _latin = RegExp('[A-Za-z]');

final _samplePatient = RegExp(r'^Sample patient (\d+) · ');

bool hasBengali(String text) => _bengali.hasMatch(text);
final _startsBengali = RegExp(r'^[^A-Za-z]*[\u0980-\u09FF]');
final _startsLatin = RegExp(r'^[^\u0980-\u09FF]*[A-Za-z]');

bool _mostlyBengali(String text) =>
    _bengali.allMatches(text).length > _latin.allMatches(text).length;

/// Server text in the selected language.
///
/// The server sends either a known word ("General") or both languages in one
/// string ("অর্ডার প্রস্তুত / Order ready"). Anything else is shown unchanged.
String serverText(Object? value) {
  final text = _oneSpelling(value);
  if (text.isEmpty) return '';
  final samplePatient = _samplePatient.firstMatch(text);
  if (samplePatient != null) {
    final number = samplePatient.group(1);
    return tr('নমুনা রোগী $number', 'Sample patient $number');
  }
  final known = _known(text);
  if (known != null) return known;
  for (final separator in const [' / ', ' · ']) {
    var start = 0;
    while (true) {
      final at = text.indexOf(separator, start);
      if (at < 0) break;
      final left = text.substring(0, at).trim();
      final right = text.substring(at + separator.length).trim();
      final leftBengali = _mostlyBengali(left);
      if (leftBengali != _mostlyBengali(right) &&
          (_latin.hasMatch(left) || leftBengali) &&
          (_latin.hasMatch(right) || !leftBengali)) {
        return _names(leftBengali == isBengaliApp ? left : right);
      }
      start = at + separator.length;
    }
  }
  // A long quote in the other language can outweigh a half, so the first
  // letter of each half decides instead.
  for (var at = text.indexOf(' / ');
      at > 0;
      at = text.indexOf(' / ', at + 3)) {
    final left = text.substring(0, at).trim();
    final right = text.substring(at + 3).trim();
    if (_startsBengali.hasMatch(left) && _startsLatin.hasMatch(right)) {
      return _names(isBengaliApp ? left : right);
    }
  }
  final mark = _leadingMark.firstMatch(text)?.group(0);
  if (mark != null && mark.length < text.length) {
    final rest = text.substring(mark.length);
    final translated = serverText(rest);
    if (translated != rest) return '$mark$translated';
  }
  for (final (pattern, bn) in _patterns) {
    final match = pattern.firstMatch(text);
    if (match != null) return isBengaliApp ? bn(match) : text;
  }
  final both = _bengaliThenEnglish.firstMatch(text);
  if (both != null && hasBengali(both[1]!) && !hasBengali(both[2]!)) {
    return tr(both[1]!, both[2]!);
  }
  return _names(_oneLanguage(text));
}

/// Text that a person typed, such as a doctor's instructions.
///
/// Only the app's own ready-made phrases are translated. Every other word is
/// kept, because dropping half of an instruction could be dangerous.
String writtenText(Object? value) {
  var text = _oneSpelling(value);
  for (final (bn, en) in _writtenChoices) {
    text = text.replaceAll('$bn · $en', tr(bn, en));
  }
  final known = _known(text);
  return known ?? _names(text);
}

/// Three Bengali letters have two encodings; this file uses the longer one.
String _oneSpelling(Object? value) => (value?.toString().trim() ?? '')
    .replaceAll('\u09df', '\u09af\u09bc')
    .replaceAll('\u09dc', '\u09a1\u09bc')
    .replaceAll('\u09dd', '\u09a2\u09bc');

const _writtenChoices = <(String, String)>[
  ('খাবারের পর', 'After meal'),
  ('খাবারের আগে', 'Before meal'),
];

final _leadingMark = RegExp(r'^[^A-Za-z0-9\u0980-\u09FF]+');
final _bengaliThenEnglish = RegExp(r'^(.+?) \((.+)\)$', dotAll: true);

/// Keeps the sentences of the selected language when a message has both.
String _oneLanguage(String text) {
  if (!hasBengali(text) || !_latin.hasMatch(text)) return text;
  final sentences = text
      .split(RegExp(r'(?<=[.।!?])\s+|\n+'))
      .where((part) => part.trim().isNotEmpty)
      .toList();
  final kept =
      sentences.where((part) => _mostlyBengali(part) == isBengaliApp).toList();
  if (kept.isEmpty || kept.length == sentences.length) return text;
  return kept.join(' ').replaceFirst('বাংলা: ', '');
}

String _bengaliDigits(String text) => text.replaceAllMapped(
      RegExp('[0-9]'),
      (match) => String.fromCharCode(0x09E6 + int.parse(match[0]!)),
    );

const _units = {'minute': 'মিনিট', 'hour': 'ঘণ্টা', 'day': 'দিন'};

/// Server sentences that contain a number.
final _patterns = <(RegExp, String Function(RegExpMatch))>[
  (
    RegExp(r'^Updated (\d+) (minute|hour|day)s? ago$'),
    (match) => '${_bengaliDigits(match[1]!)} ${_units[match[2]]} আগে হালনাগাদ',
  ),
  (RegExp(r'^Updated on (.+)$'), (match) => 'হালনাগাদ: ${match[1]}'),
  (
    RegExp(r'^Not in medicine catalog — (\d+) community report\(s\) filed$'),
    (match) => 'ওষুধের তালিকায় নেই; ${_bengaliDigits(match[1]!)}টি প্রতিবেদন আছে',
  ),
  (
    RegExp(r'^(\d+) confirmed suspicious report\(s\) for this barcode$'),
    (match) =>
        'এই বারকোড নিয়ে ${_bengaliDigits(match[1]!)}টি নিশ্চিত সন্দেহজনক প্রতিবেদন',
  ),
  (
    RegExp(r'^(\d+) unconfirmed community report\(s\) — under review$'),
    (match) =>
        '${_bengaliDigits(match[1]!)}টি অনিশ্চিত প্রতিবেদন পর্যালোচনায় আছে',
  ),
  (
    RegExp(r'^Price mismatch: scanned ([\d.]+) vs catalog MRP ([\d.]+)'),
    (match) => 'দাম মেলে না: স্ক্যানে ৳${match[1]}, তালিকায় ৳${match[2]}',
  ),
  (
    RegExp(r'^Price within expected range \(MRP: ([\d.]+)\)$'),
    (match) => 'দাম স্বাভাবিক সীমায় (তালিকায় ৳${match[1]})',
  ),
  (
    RegExp(r'^Catalog MRP: ([\d.]+)$'),
    (match) => 'তালিকার দাম: ৳${match[1]}',
  ),
];

/// A status code such as `pending` or `in_stock` as a readable word.
String statusText(Object? value) {
  final code = value?.toString().trim() ?? '';
  final pair = _statuses[code.toLowerCase().replaceAll(RegExp(r'[ -]'), '_')];
  return pair == null ? serverText(code) : tr(pair.$1, pair.$2);
}

/// Rebuilds every widget below [context], including pages that are already
/// open, so that a language change reaches `const` widgets too.
void rebuildAllText(BuildContext context) {
  void visit(Element element) {
    element.markNeedsBuild();
    element.visitChildren(visit);
  }

  (context as Element).visitChildren(visit);
}

String? _known(String text) {
  final key = text.toLowerCase();
  for (final (bn, en) in _phrases) {
    if (key == en.toLowerCase() || text == bn) return tr(bn, en);
  }
  return null;
}

String _names(String text) {
  var result = text;
  for (final (bn, en) in _sampleNames) {
    result = isBengaliApp
        ? result.replaceAll(en, bn)
        : result.replaceAll(bn, en);
  }
  return result;
}

const _statuses = <String, (String, String)>{
  'pending': ('অপেক্ষমাণ', 'Pending'),
  'waiting': ('অপেক্ষমাণ', 'Waiting'),
  'processing': ('প্রক্রিয়াধীন', 'Processing'),
  'confirmed': ('নিশ্চিত', 'Confirmed'),
  'completed': ('সম্পন্ন', 'Completed'),
  'cancelled': ('বাতিল', 'Cancelled'),
  'upcoming': ('আসন্ন', 'Upcoming'),
  'placed': ('নতুন', 'Placed'),
  'accepted': ('গৃহীত', 'Accepted'),
  'ready': ('প্রস্তুত', 'Ready'),
  'delivered': ('ডেলিভার হয়েছে', 'Delivered'),
  'rejected': ('প্রত্যাখ্যাত', 'Rejected'),
  'issued': ('জারি হয়েছে', 'Issued'),
  'verified': ('যাচাইকৃত', 'Verified'),
  'approved': ('অনুমোদিত', 'Approved'),
  'admin_approved': ('অনুমোদিত', 'Approved'),
  'pending_admin_review': ('পর্যালোচনা বাকি', 'Pending review'),
  'paid': ('পরিশোধিত', 'Paid'),
  'unpaid': ('অপরিশোধিত', 'Unpaid'),
  'failed': ('ব্যর্থ', 'Failed'),
  'refunded': ('ফেরত দেওয়া হয়েছে', 'Refunded'),
  'initiated': ('শুরু হয়েছে', 'Started'),
  'validated': ('নিশ্চিত', 'Confirmed'),
  'successful': ('সফল', 'Successful'),
  'success': ('সফল', 'Successful'),
  'cod_pending': ('নগদ দেওয়া বাকি', 'Cash due'),
  'cash_on_delivery': ('ক্যাশ অন ডেলিভারি', 'Cash on delivery'),
  'cod': ('ক্যাশ অন ডেলিভারি', 'Cash on delivery'),
  'pickup': ('সংগ্রহ', 'Pickup'),
  'delivery': ('ডেলিভারি', 'Delivery'),
  'open': ('খোলা', 'Open'),
  'fulfilled': ('পূরণ হয়েছে', 'Fulfilled'),
  'active': ('সক্রিয়', 'Active'),
  'in_stock': ('মজুত আছে', 'In Stock'),
  'available': ('মজুত আছে', 'Available'),
  'low_stock': ('কম মজুত', 'Low Stock'),
  'out_of_stock': ('মজুত নেই', 'Out of Stock'),
  'emergency': ('জরুরি', 'Emergency'),
  'urgent': ('জরুরি', 'Urgent'),
  'normal': ('সাধারণ', 'Normal'),
  'unknown': ('অজানা', 'Unknown'),
};

// Names of the seeded sample doctors, hospitals and patients.
const _sampleNames = <(String, String)>[
  ('ডা. নমুনা ইসলাম', 'Dr. Sample Islam'),
  ('ডা. নমুনা বেগম', 'Dr. Sample Begum'),
  ('ডা. নমুনা হাসান', 'Dr. Sample Hasan'),
  ('নমুনা মেডিকেল', 'Sample Medical'),
  ('নমুনা হাসপাতাল', 'Sample Hospital'),
  ('নমুনা চাইল্ড কেয়ার', 'Sample Child Care'),
  ('নমুনা রোগী', 'Sample patient'),
  ('নমুনা ফার্মেসি', 'Sample pharmacy'),
  ('নমুনা ফার্মেসি', 'Sample Pharmacy'),
  ('নমুনা অবস্থান:', 'Sample location near'),
  ('নমুনা:', 'Sample data:'),
];

const _phrases = <(String, String)>[
  ('জরুরি সহায়তা প্রয়োজন', 'Emergency help needed'),
  // Specialties
  ('সাধারণ', 'General'),
  ('জেনারেল মেডিসিন', 'General Medicine'),
  ('মেডিসিন', 'Medicine'),
  ('ইন্টারনাল মেডিসিন', 'Internal Medicine'),
  ('সাধারণ স্ত্রীরোগ', "Women's health"),
  ('স্ত্রীরোগ ও প্রসূতি', 'Gynecology & Obstetrics'),
  ('স্ত্রীরোগ', 'Gynecology'),
  ('শিশু', 'Pediatrics'),
  ('হৃদরোগ', 'Cardiology'),
  ('চর্মরোগ', 'Dermatology'),
  ('স্নায়ুরোগ', 'Neurology'),
  ('হাড় ও জোড়া', 'Orthopedics'),
  ('নাক, কান ও গলা', 'ENT'),
  ('চক্ষু', 'Ophthalmology'),
  ('মানসিক স্বাস্থ্য', 'Psychiatry'),
  ('ডায়াবেটিস ও হরমোন', 'Endocrinology'),
  ('পরিপাকতন্ত্র', 'Gastroenterology'),
  ('কিডনি রোগ', 'Nephrology'),
  ('ইউরোলজি', 'Urology'),
  ('বক্ষব্যাধি', 'Pulmonology'),
  ('ক্যান্সার', 'Oncology'),
  ('সার্জারি', 'Surgery'),
  ('জেনারেল সার্জারি', 'General Surgery'),
  ('দন্ত', 'Dentistry'),
  ('জরুরি চিকিৎসা', 'Emergency Medicine'),
  // Consultation types
  ('ভিডিও', 'Video'),
  ('ক্লিনিক', 'Clinic'),
  ('চেম্বারে', 'in_person'),
  // Dosage forms
  ('ট্যাবলেট', 'Tablet'),
  ('ক্যাপসুল', 'Capsule'),
  ('সিরাপ', 'Syrup'),
  ('সাসপেনশন', 'Suspension'),
  ('ইনজেকশন', 'Injection'),
  ('ক্রিম', 'Cream'),
  ('মলম', 'Ointment'),
  ('জেল', 'Gel'),
  ('চোখের ড্রপ', 'Eye Drops'),
  ('চোখের ড্রপ', 'Ophthalmic Solution'),
  ('ড্রপ', 'Drops'),
  ('ইনহেলার', 'Inhaler'),
  ('পাউডার', 'Powder'),
  ('সাপোজিটরি', 'Suppository'),
  ('ওরাল সলিউশন', 'Oral Solution'),
  // Labels
  ('নমুনা', 'Sample data'),
  ('নমুনা', 'Sample data · DEMO'),
  ('এইমাত্র', 'just now'),
  ('এইমাত্র হালনাগাদ', 'Updated just now'),
  ('পার্টনার ফার্মেসি', 'Partner pharmacy'),
  ('কমিউনিটি মানচিত্র', 'Community map data'),
  // Scanner
  ('তালিকায় মিলেছে, তথ্য পাওয়া গেছে', 'Catalog match — information found'),
  (
    'তথ্য পাওয়া গেছে, তবে প্যাকেট যাচাই হয়নি',
    'Information found but package unverified'
  ),
  ('মেয়াদোত্তীর্ণ ওষুধ', 'Expired medicine detected'),
  ('দাম মেলে না', 'Price mismatch detected'),
  (
    'আগে সন্দেহজনক হিসেবে জানানো হয়েছে',
    'Previously reported as suspicious'
  ),
  (
    'সন্দেহজনক; পেশাদার কাউকে দেখান',
    'Suspicious — professional verification recommended'
  ),
  ('যাচাই হয়নি; তালিকায় নেই', 'Unverified — not found in catalog'),
  ('ওষুধের তালিকায় আছে', 'Found in medicine catalog'),
  ('কোনো সন্দেহজনক প্রতিবেদন নেই', 'No suspicious reports on record'),
  ('বারকোডটি ওষুধের তালিকায় নেই', 'Barcode not found in medicine database'),
  // Symptom check
  ('জরুরি: জীবনের ঝুঁকি থাকতে পারে', 'EMERGENCY — Life-threatening warning'),
  ('দ্রুত ডাক্তার দেখান', 'URGENT'),
  ('সাধারণ', 'ROUTINE'),
  ('নিজের যত্ন', 'SELF_CARE'),
  ('আরও তথ্য দিন', 'INSUFFICIENT'),
  (
    'এখনই ৯৯৯-এ কল করুন বা নিকটস্থ জরুরি বিভাগে যান।',
    'Call 999 or go to the nearest emergency room immediately.'
  ),
  (
    'এখনই ৯৯৯-এ কল করুন বা নিকটস্থ জরুরি বিভাগে যান। একা থাকবেন না; বিশ্বস্ত কাউকে পাশে থাকতে বলুন।',
    'Call 999 now, or go to the nearest emergency room. Do not stay alone: ask someone you trust to stay with you.'
  ),
  (
    'আজই ডাক্তার দেখান; ততক্ষণ বিশ্রাম নিন ও পানি পান করুন।',
    'Arrange a same-day medical assessment; follow safe hydration & rest meanwhile.'
  ),
  (
    'নিচের ঘরোয়া যত্ন নিন; উপসর্গ না কমলে ডাক্তারের অ্যাপয়েন্টমেন্ট নিন।',
    'Follow safe home care steps below and book a routine doctor appointment if symptoms persist.'
  ),
  (
    'নিচের ঘরোয়া যত্ন নিন, উপসর্গ খেয়াল রাখুন; বাড়লে ডাক্তার দেখান।',
    'Follow safe home care steps below, monitor symptoms, and consult a doctor if they worsen.'
  ),
  (
    'উপসর্গ কখন শুরু হয়েছে, কতটা তীব্র এবং কোনো বিপদচিহ্ন আছে কি না লিখুন।',
    'Describe when symptoms started, their severity, and any red flags.'
  ),
  (
    'মেডিসিন / জরুরি চিকিৎসা',
    'General Medicine / Emergency Medicine'
  ),
  (
    'হৃদরোগ বিশেষজ্ঞ / জরুরি চিকিৎসা',
    'Cardiologist / Emergency Medicine'
  ),
  ('উপসর্গগুলো দ্রুত ডাক্তারের দেখা দরকার', 'Symptoms need prompt clinical review'),
  ('বুকে ব্যথা', 'Chest Pain'),
  ('শ্বাসকষ্ট', 'Breathing difficulty'),
  ('সম্ভাব্য হার্ট অ্যাটাক', 'Possible heart attack'),
  (
    'জ্ঞান হারানো বা শ্বাসের জরুরি অবস্থা',
    'Loss of consciousness or breathing emergency'
  ),
  (
    'সম্ভাব্য স্ট্রোক বা মারাত্মক রক্তপাত',
    'Possible stroke or severe bleeding'
  ),
  ('সম্ভাব্য তীব্র অ্যালার্জি', 'Possible severe allergic reaction'),
  ('নিজের ক্ষতির ঝুঁকি', 'Risk of self-harm'),
  ('গর্ভাবস্থায় রক্তপাত', 'Bleeding during pregnancy'),
  ('সম্ভাব্য বিষক্রিয়া, অতিরিক্ত ওষুধ বা সাপের কামড়', 'Possible poisoning, overdose or snake bite'),
  // Admin
  (
    'নমুনা ডেটা: ১০০টি কৃত্রিম উদাহরণে (DS-1) তৈরি। আসল রোগীর তথ্য নয়; ফলাফল বাস্তব নির্ভুলতা বোঝায় না।',
    'Sample data — Synthetic demo (DS-1, 100 synthetic examples). Not real clinical data. Metrics are NOT real-world model accuracy.'
  ),
  // Payment notices
  (
    'ক্যাশ অন ডেলিভারি; অর্ডার পৌঁছালে টাকা দিন।',
    'Cash on delivery selected; payment is due when the order arrives.'
  ),
  (
    'অর্ডার সংগ্রহের সময় নগদ টাকা দিন।',
    'Cash payment is due when the order is collected.'
  ),
  (
    'SSLCommerz সার্ভার পেমেন্ট নিশ্চিত করে।',
    'Payment status is confirmed by SSLCommerz server validation.'
  ),
  (
    'SSLCommerz পেমেন্ট নিশ্চিত করেছে।',
    'Payment was validated by SSLCommerz.'
  ),
  ('খাবারের পর', 'After meal'),
  ('খাবারের আগে', 'Before meal'),
  ('অ্যাপে বুক করা', 'Booked in the app'),
  ('স্যান্ডবক্স ডেমো, আসল টাকা নয়।', 'Sandbox - demo, no real money.'),
  ('স্যান্ডবক্স ডেমো, আসল টাকা নয়', 'Sandbox - demo, no real money'),
  // Sample appointments
  ('৩৪ বছর · পুরুষ', '34 yrs · Male'),
  ('২৮ বছর · নারী', '28 yrs · Female'),
  ('৪২ বছর · পুরুষ', '42 yrs · Male'),
  (
    'নমুনা: ২ দিন ধরে জ্বর ও গায়ে ব্যথা',
    'Sample data: Fever & body ache for 2 days'
  ),
  ('নমুনা: অ্যাসিডিটি ও অস্বস্তি', 'Sample data: Acidity and discomfort'),
  ('নমুনা: মৌসুমি হাঁচি', 'Sample data: Seasonal sneezing'),
  // Server messages
  ('ইমেইল/ফোন বা পাসওয়ার্ড ভুল', 'Invalid email/phone or password'),
  ('আবার প্রবেশ করুন', 'Could not validate credentials'),
  ('এই সময়টি আর খালি নেই', 'Doctor slot is no longer available'),
  ('ডাক্তার পাওয়া যায়নি', 'Doctor not found'),
  ('অ্যাপয়েন্টমেন্ট পাওয়া যায়নি', 'Appointment not found'),
  (
    'শুধু আসন্ন অ্যাপয়েন্টমেন্ট বাতিল করা যায়',
    'Only an upcoming appointment can be cancelled'
  ),
  (
    'এই নিবন্ধন নম্বরটি অন্য একটি প্রোফাইলে আছে',
    'This registration number is already on a profile'
  ),
  (
    'ডাক্তার এখনও নিবন্ধন নম্বর দেননি',
    'The doctor has not entered a registration number yet'
  ),
  (
    'অ্যাডমিন অনুমোদনের আগে প্রেসক্রিপশন দেওয়া যাবে না',
    'Prescription issuing is disabled until admin review is approved'
  ),
  ('আগে আপনার ডাক্তার প্রোফাইল পূরণ করুন', 'Complete your doctor profile first'),
  ('এই মোবাইল নম্বরটি নিবন্ধিত', 'Phone number is already registered'),
  (
    'অর্ডারের আগে অ্যাকাউন্টে ফোন নম্বর যোগ করুন',
    'Add a phone number to your account before checkout'
  ),
  (
    'একটি ওষুধ আর পাওয়া যাচ্ছে না; আবার বাছাই করুন',
    'A selected medicine is unavailable; choose it again'
  ),
  (
    'এক বা একাধিক ওষুধ পাওয়া যাচ্ছে না',
    'One or more medicines are unavailable'
  ),
  ('তালিকা থেকে ওষুধ বাছাই করুন', 'Choose a medicine from the catalog'),
  ('একটি ওষুধ একবারই দেওয়া যায়', 'Each medicine can appear once'),
  ('ওষুধটি পাওয়া যায়নি', 'Medicine not found'),
  ('ফার্মেসিটি পাওয়া যায়নি', 'Pharmacy not found'),
  ('অর্ডারটি পাওয়া যায়নি', 'Order not found'),
  ('অর্ডারের অবস্থা বদলানো যাবে না', 'Order status cannot be changed'),
  (
    'পেমেন্ট নিশ্চিত হওয়ার আগে অর্ডার পূরণ করা যাবে না',
    'Order cannot be fulfilled until payment is confirmed'
  ),
  ('পেমেন্ট আগেই সম্পন্ন হয়েছে', 'Payment is already completed'),
  ('পেমেন্ট পাওয়া যায়নি', 'Payment not found'),
  ('প্রেসক্রিপশন পাওয়া যায়নি', 'Prescription not found'),
  ('রোগীর অ্যাকাউন্ট পাওয়া যায়নি', 'Patient account not found'),
  ('রেকর্ডটি পাওয়া যায়নি', 'Record not found'),
  ('রিসেট কোড ভুল বা মেয়াদ শেষ', 'Invalid or expired reset code'),
  (
    'সর্বোচ্চ চেষ্টা হয়েছে; নতুন কোড নিন',
    'Maximum attempts reached; request a new reset code'
  ),
  ('বর্তমান পাসওয়ার্ড ভুল', 'Current password is incorrect'),
  (
    'নতুন পাসওয়ার্ড কমপক্ষে ৮ অক্ষরের হতে হবে',
    'New password must be at least 8 characters'
  ),
  (
    'এই অ্যাকাউন্টে কোনো ফার্মেসি নেই',
    'No pharmacy is assigned to this account'
  ),
  (
    'এই অ্যাকাউন্টে আগেই একটি ফার্মেসি আছে',
    'A pharmacy profile is already registered for this account'
  ),
  ('রক্তের অনুরোধটি পাওয়া যায়নি', 'Blood request not found'),
  ('রক্তের অনুরোধটি আর খোলা নেই', 'Blood request is no longer open'),
  (
    'নিজের অনুরোধ নিজে গ্রহণ করা যায় না',
    'Request owner cannot accept their own request'
  ),
  ('দাতার নাম ও ফোন দিন', 'Donor name and phone are required'),
  ('SOS অনুরোধটি আর খোলা নেই', 'SOS request is no longer available'),
  ('ছবি ৫ MB বা ছোট হতে হবে', 'Avatar must be 5 MB or smaller'),
  ('JPEG, PNG বা WebP ছবি দিন', 'Avatar must be a JPEG, PNG, or WebP image'),
  ('কোনো ডাক্তার দেখান', 'Please consult a doctor.'),
];

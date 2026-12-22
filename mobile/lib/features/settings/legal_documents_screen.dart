import 'package:flutter/material.dart';
import '../../shared/localization/tr.dart';
import '../../shared/widgets/glass_components.dart';

enum LegalDocumentType { privacy, terms, medicalDisclaimer }

class LegalDocumentScreen extends StatelessWidget {
  final LegalDocumentType type;

  const LegalDocumentScreen({super.key, required this.type});

  String get _title {
    switch (type) {
      case LegalDocumentType.privacy:
        return tr('গোপনীয়তা নীতি', 'Privacy Policy');
      case LegalDocumentType.terms:
        return tr('ব্যবহারের শর্তাবলি', 'Terms');
      case LegalDocumentType.medicalDisclaimer:
        return tr('চিকিৎসা সংক্রান্ত সতর্কতা', 'Medical Disclaimer');
    }
  }

  List<String> _paragraphs(BuildContext context) {
    final isBengali = Localizations.localeOf(context).languageCode == 'bn';
    switch (type) {
      case LegalDocumentType.privacy:
        return isBengali
            ? [
                'HealthBridge BD প্রোফাইল সম্পাদনা ও স্বাস্থ্য-সেবা ফিচার চালাতে আপনার দেওয়া নাম, ফোন, ঠিকানা, রক্তের গ্রুপ, অ্যালার্জি, জরুরি যোগাযোগ এবং প্রোফাইল ছবি ব্যবহার করে।',
                'এই তথ্য আপনার অ্যাকাউন্টের সঙ্গে সংরক্ষিত হয় এবং সংশ্লিষ্ট ফিচার দেখানোর জন্য ব্যবহৃত হয়। সংবেদনশীল স্বাস্থ্যতথ্য দেওয়া ঐচ্ছিক।',
                'SOS পাঠালে কাছের ফার্মেসি আপনার নাম, ফোন ও দূরত্ব পায়; কাছের ব্যবহারকারীরা নাম ও দূরত্ব দেখেন; যিনি সাড়া দেন তিনি ফোন ও অবস্থান পান। রক্তের অনুরোধ সব লগইন করা ব্যবহারকারী দেখেন, তবে ফোন নম্বর শুধু দাতা ও অনুরোধকারী পরস্পর দেখেন। অ্যাডমিন সব জরুরি অনুরোধ দেখতে পারেন।',
                'সেটিংস থেকে অ্যাকাউন্ট মুছলে প্রবেশ বন্ধ হয় এবং প্রোফাইল শনাক্তকারী তথ্য ও ছবি মুছে দেওয়া হয়। আইনগত বা সেবা-রেকর্ডের প্রয়োজনে কিছু লেনদেন বা চিকিৎসা রেকর্ড নিষ্ক্রিয় অ্যাকাউন্ট রেকর্ডের সঙ্গে সংরক্ষিত থাকতে পারে।',
                'এটি একটি শিক্ষামূলক প্রকল্প। গোপনীয়তা বা তথ্য মুছে ফেলার অনুরোধে অ্যাপের সহায়তা চ্যানেলে যোগাযোগ করুন।',
              ]
            : [
                'HealthBridge BD uses the name, phone, address, blood group, allergies, emergency contact, and profile photo you provide to operate profile and healthcare features.',
                'This information is stored with your account and used to provide the related features. Providing sensitive health information is optional.',
                'When you send an SOS, nearby pharmacies get your name, phone and distance; nearby users see your name and distance; whoever answers gets your phone and location. Every signed-in user can see blood requests, but only the donor and the requester see each other\'s phone number. Admins can see all emergency requests.',
                'Deleting your account from Settings disables access and removes profile identifiers and the profile photo. Some transaction or clinical records may be retained with an inactive account record where required for legal or service-record purposes.',
                'This is an educational project. Contact the app support channel with privacy or deletion requests.',
              ];
      case LegalDocumentType.terms:
        return isBengali
            ? [
                'HealthBridge BD একটি শিক্ষামূলক প্রকল্প। এতে নমুনা বা প্রদর্শনী তথ্য থাকতে পারে; বাস্তব সেবা, চিকিৎসক, ফার্মেসি বা লেনদেনের নিশ্চয়তা দেওয়া হয় না।',
                'অ্যাকাউন্টের তথ্য সঠিক ও হালনাগাদ রাখুন এবং নিজের লগইন তথ্য সুরক্ষিত রাখুন। অন্যের স্বাস্থ্যতথ্য অনুমতি ছাড়া যোগ করবেন না।',
                'অ্যাপটি জরুরি পরিষেবা নয়। জরুরি পরিস্থিতিতে ৯৯৯-এ কল করুন বা নিকটস্থ জরুরি চিকিৎসা নিন।',
              ]
            : [
                'HealthBridge BD is an educational project. It may contain sample or demonstration information and does not guarantee real services, providers, pharmacies, or transactions.',
                'Keep account information accurate and protect your sign-in credentials. Do not submit another person’s health information without permission.',
                'The app is not an emergency service. In an emergency, call 999 or seek local emergency care.',
              ];
      case LegalDocumentType.medicalDisclaimer:
        return isBengali
            ? [
                'HealthBridge BD-এর তথ্য ও উপকরণ সাধারণ শিক্ষামূলক সহায়তার জন্য। উপসর্গ-সংক্রান্ত ফিচার কেবল প্রাথমিক ট্রায়াজ সহায়তা; এটি রোগ নির্ণয় বা চিকিৎসা-পরামর্শ নয়।',
                'অ্যাপের কোনো ফলাফল, ওষুধের তথ্য বা কথোপকথনকে চিকিৎসকের মূল্যায়নের বিকল্প হিসেবে ব্যবহার করবেন না। ওষুধ শুরু, বন্ধ বা পরিবর্তনের আগে যোগ্য স্বাস্থ্য-পেশাজীবীর সঙ্গে কথা বলুন।',
                'তীব্র বা দ্রুত অবনতিশীল উপসর্গে অবিলম্বে জরুরি সহায়তা নিন; বাংলাদেশে ৯৯৯-এ কল করুন।',
              ]
            : [
                'HealthBridge BD information and tools are for general educational support. Symptom features provide triage support only; they do not diagnose conditions or provide medical advice.',
                'Do not use app results, medicine information, or chat as a substitute for professional evaluation. Consult a qualified health professional before starting, stopping, or changing medication.',
                'For severe or rapidly worsening symptoms, seek emergency help immediately; in Bangladesh, call 999.',
              ];
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: const HealthBridgeBackButton(),
        title: Text(_title),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          for (final paragraph in _paragraphs(context))
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Text(
                paragraph,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
            ),
        ],
      ),
    );
  }
}

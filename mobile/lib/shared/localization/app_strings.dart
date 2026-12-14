import 'package:flutter/widgets.dart';
import 'app_locale_controller.dart';

class AppStrings {
  static const Map<String, Map<String, String>> _values = {
    'nav.home': {'bn': 'হোম', 'en': 'Home'},
    'nav.doctors': {'bn': 'ডাক্তার', 'en': 'Doctors'},
    'nav.medicine': {'bn': 'ওষুধ', 'en': 'Medicine'},
    'nav.records': {'bn': 'রেকর্ড', 'en': 'Records'},
    'nav.more': {'bn': 'আরও', 'en': 'More'},
    'home.title': {'bn': 'হোম', 'en': 'Home'},
    'home.greeting': {'bn': 'স্বাগতম', 'en': 'Welcome'},
    'home.search': {
      'bn': 'ডাক্তার বা ওষুধ খুঁজুন...',
      'en': 'Find doctors or medicines...'
    },
    'home.quick_services': {'bn': 'দ্রুত সেবা', 'en': 'Quick services'},
    'home.doctors': {'bn': 'ডাক্তার', 'en': 'Doctors'},
    'home.medicine': {'bn': 'ওষুধ', 'en': 'Medicine'},
    'home.sos': {'bn': 'জরুরি SOS', 'en': 'Emergency SOS'},
    'home.scan': {'bn': 'স্ক্যান', 'en': 'Scan'},
    'home.prescription': {'bn': 'প্রেসক্রিপশন', 'en': 'Prescription'},
    'home.symptoms': {'bn': 'উপসর্গ যাচাই', 'en': 'Symptom check'},
    'home.orders': {'bn': 'অর্ডার', 'en': 'Orders'},
    'home.payments': {'bn': 'পেমেন্ট ইতিহাস', 'en': 'Payment history'},
    'home.records': {'bn': 'স্বাস্থ্য রেকর্ড', 'en': 'Health records'},
    'home.blood': {'bn': 'রক্তের অনুরোধ', 'en': 'Blood request'},
    'home.appointments': {'bn': 'অ্যাপয়েন্টমেন্ট', 'en': 'Appointments'},
    'home.reminders': {'bn': 'ওষুধের রিমাইন্ডার', 'en': 'Medicine reminders'},
    'home.activity': {'bn': 'আমার ইতিহাস', 'en': 'My Activity'},
    'home.count': {'bn': '১৫টি সেবা', 'en': '15 services'},
    'doctors.title': {'bn': 'ডাক্তার খুঁজুন', 'en': 'Find doctors'},
    'doctors.search': {
      'bn': 'ডাক্তার বা বিশেষজ্ঞতা খুঁজুন',
      'en': 'Search doctors or specialty'
    },
    'doctors.all': {'bn': 'সব', 'en': 'All'},
    'doctors.general': {'bn': 'সাধারণ', 'en': 'General'},
    'doctors.womens_health': {'bn': 'সাধারণ স্ত্রীরোগ', 'en': "Women's health"},
    'doctors.pediatrics': {'bn': 'শিশু', 'en': 'Pediatrics'},
    'doctors.no_results': {
      'bn': 'কোন ডাক্তার পাওয়া যায়নি',
      'en': 'No doctors found'
    },
    'doctors.book': {'bn': 'বুক করুন', 'en': 'Book'},
    'doctors.distance': {'bn': 'দূরত্ব', 'en': 'Distance'},
    'doctors.fee': {'bn': 'ফি', 'en': 'Fee'},
    'appointments.title': {
      'bn': 'আমার অ্যাপয়েন্টমেন্ট',
      'en': 'My appointments'
    },
    'appointments.upcoming': {'bn': 'আসন্ন', 'en': 'Upcoming'},
    'appointments.completed': {'bn': 'সম্পন্ন', 'en': 'Completed'},
    'appointments.cancelled': {'bn': 'বাতিল', 'en': 'Cancelled'},
    'appointments.none': {
      'bn': 'কোন অ্যাপয়েন্টমেন্ট নেই',
      'en': 'No appointments'
    },
    'appointments.waiting_room': {'bn': 'অপেক্ষার কক্ষ', 'en': 'Waiting room'},
    'appointments.feedback': {'bn': 'মতামত', 'en': 'Feedback'},
    'appointments.cancel': {'bn': 'বাতিল', 'en': 'Cancel'},
    'appointments.sample': {
      'bn': 'নমুনা ডেটা · Sample data',
      'en': 'Sample data'
    },
    'settings.title': {'bn': 'প্রোফাইল ও সেটিংস', 'en': 'Profile & settings'},
    'settings.language': {'bn': 'ভাষা', 'en': 'Language'},
    'activity.title': {'bn': 'আমার ইতিহাস', 'en': 'My Activity'},
    'activity.appointments': {'bn': 'অ্যাপয়েন্টমেন্ট', 'en': 'Appointments'},
    'activity.prescriptions': {'bn': 'ই-প্রেসক্রিপশন', 'en': 'E-Prescriptions'},
    'activity.orders': {'bn': 'ফার্মেসি অর্ডার', 'en': 'Pharmacy Orders'},
    'activity.receipt': {'bn': 'ডিজিটাল রসিদ', 'en': 'Digital Receipt'},
    'reminders.title': {'bn': 'ওষুধের রিমাইন্ডার', 'en': 'Medicine reminders'},
    'settings.edit_profile': {'bn': 'প্রোফাইল সম্পাদনা', 'en': 'Edit profile'},
    'settings.payment_history': {
      'bn': 'পেমেন্ট ইতিহাস',
      'en': 'Payment history'
    },
    'settings.notifications': {'bn': 'নোটিফিকেশন', 'en': 'Notifications'},
    'settings.save': {'bn': 'সেটিংস সংরক্ষণ করুন', 'en': 'Save settings'},
    'settings.orders': {'bn': 'ওষুধ অর্ডার', 'en': 'Orders'},
    'settings.appointments': {'bn': 'অ্যাপয়েন্টমেন্ট', 'en': 'Appointments'},
    'settings.blood': {'bn': 'রক্তের অনুরোধ', 'en': 'Blood request'},
    'settings.sos': {'bn': 'জরুরি SOS', 'en': 'Emergency SOS'},
    'settings.notifications_page': {'bn': 'নোটিফিকেশন', 'en': 'Notifications'},
    'settings.pharmacy_stock': {'bn': 'ফার্মেসি স্টক', 'en': 'Pharmacy stock'},
    'settings.sample': {'bn': 'নমুনা ডেটা · Sample data', 'en': 'Sample data'},
    'records.title': {'bn': 'স্বাস্থ্য রেকর্ড', 'en': 'Health records'},
    'records.none': {'bn': 'কোন হেলথ রেকর্ড নেই', 'en': 'No health records'},
    'records.add': {'bn': 'নতুন রেকর্ড', 'en': 'Add record'},
    'records.sample': {'bn': 'নমুনা ডেটা · Sample data', 'en': 'Sample data'},
    'records.delete_failed': {
      'bn': 'রেকর্ড মুছে ফেলা যায়নি',
      'en': 'Could not delete record'
    },
    'records.update_failed': {
      'bn': 'রেকর্ড আপডেট করা যায়নি',
      'en': 'Could not update record'
    },
    'records.load_failed': {
      'bn': 'হেলথ রেকর্ড সার্ভার থেকে লোড করা যায়নি',
      'en': 'Could not load health records'
    },
    'sos.title': {'bn': 'জরুরি SOS', 'en': 'Emergency SOS'},
    'sos.call': {'bn': 'Call 999', 'en': 'Call 999'},
    'sos.send': {'bn': 'SOS অ্যালার্ট পাঠান', 'en': 'Send SOS alert'},
    'sos.blood': {'bn': 'রক্তের অনুরোধ', 'en': 'Blood request'},
    'sos.none': {'bn': 'কোন SOS অ্যালার্ট নেই', 'en': 'No SOS alerts'},
    'sos.sample': {'bn': 'নমুনা ডেটা · Sample data', 'en': 'Sample data'},
    'sos.failed': {
      'bn': 'SOS প্রতিক্রিয়া লোড করা যায়নি',
      'en': 'Could not load SOS responses'
    },
    'blood.title': {'bn': 'রক্তের অনুরোধ', 'en': 'Blood request'},
    'blood.create': {'bn': 'অনুরোধ তৈরি করুন', 'en': 'Create request'},
    'blood.requester_name': {'bn': 'অনুরোধকারীর নাম', 'en': 'Requester name'},
    'blood.requester_phone': {'bn': 'যোগাযোগের ফোন', 'en': 'Contact phone'},
    'blood.hospital': {'bn': 'হাসপাতাল', 'en': 'Hospital'},
    'blood.units': {'bn': 'রক্তের ইউনিট', 'en': 'Units needed'},
    'blood.donate': {'bn': 'আমি রক্ত দিতে পারি', 'en': 'I can donate'},
    'blood.accepted': {'bn': 'দাতা গ্রহণ করা হয়েছে', 'en': 'Donor accepted'},
    'blood.fulfill': {'bn': 'অনুরোধ পূরণ হয়েছে', 'en': 'Mark fulfilled'},
    'blood.none': {'bn': 'কোনো অনুরোধ নেই', 'en': 'No requests'},
    'more.title': {'bn': 'আরও সেবা', 'en': 'More services'},
    'orders.title': {'bn': 'ওষুধ অর্ডার', 'en': 'Orders'},
  };

  static String text(BuildContext context, String key) {
    final language = appLocaleController.languageCode;
    return _values[key]?[language] ?? _values[key]?['bn'] ?? key;
  }
}

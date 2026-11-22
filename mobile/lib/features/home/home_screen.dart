import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/services/pharmacy_service.dart';
import '../../shared/theme/app_colors.dart';
import '../doctor/doctor_screen.dart';
import '../medicine_finder/medicine_finder_screen.dart';
import '../prescription/prescription_scan_demo_screen.dart';
import '../scanner/medicine_scanner_screen.dart';
import '../symptom_checker/symptom_checker_screen.dart';
import '../notifications/notifications_screen.dart';
import '../appointments/appointments_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _pharmacyService = PharmacyService();
  List<PharmacyModel> _pharmacies = [];
  bool _isLoadingPharmacies = false;
  String? _pharmacyError;
  bool _showInfoBanner = true;
  static const int _notificationCount = 0;

  @override
  void initState() {
    super.initState();
    _loadPharmacies();
  }

  Future<void> _loadPharmacies() async {
    setState(() {
      _isLoadingPharmacies = true;
      _pharmacyError = null;
    });

    try {
      final pharmacies = await _pharmacyService.getNearbyPharmacies();
      if (!mounted) return;
      setState(() {
        _pharmacies = pharmacies;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _pharmacyError = 'Could not load pharmacies';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingPharmacies = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildTopBar(),
              const SizedBox(height: 14),
              _buildHeader(),
              const SizedBox(height: 16),
              _buildSearchBar(),
              const SizedBox(height: 24),
              if (_showInfoBanner) ...[
                _buildInfoBanner(),
                const SizedBox(height: 20),
              ],
              _buildQuickActionsHeader(),
              const SizedBox(height: 10),
              _buildQuickActions(),
              const SizedBox(height: 24),
              _buildDoctorSection(),
              const SizedBox(height: 24),
              _buildPharmacySectionHeader(),
              const SizedBox(height: 12),
              _buildPharmacyContent(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: AppColors.primaryLight,
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(Icons.health_and_safety, color: AppColors.primary),
        ),
        const SizedBox(width: 9),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'HEALTHBRIDGE BD',
              style: GoogleFonts.poppins(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: AppColors.primaryDark,
              ),
            ),
            Text(
              'Home',
              style: GoogleFonts.poppins(
                fontSize: 11,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
        const Spacer(),
        GestureDetector(
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => const NotificationsScreen(),
            ),
          ),
          child: const Icon(
            Icons.notifications_none_outlined,
            color: AppColors.textPrimary,
            size: 22,
          ),
        ),
        const SizedBox(width: 12),
        GestureDetector(
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => const AppointmentsScreen(),
            ),
          ),
          child: const CircleAvatar(
            radius: 16,
            backgroundColor: AppColors.primaryLight,
            child:
                Icon(Icons.person_outline, color: AppColors.primary, size: 19),
          ),
        ),
        const SizedBox(width: 10),
        GestureDetector(
          onTap: _showComingSoon,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: Text(
              'বাং|EN',
              style: GoogleFonts.poppins(
                fontSize: 9,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primary, AppColors.primaryDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryDark.withValues(alpha: 0.2),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 25,
            backgroundColor: Colors.white.withValues(alpha: 0.2),
            child:
                const Icon(Icons.person_outline, color: Colors.white, size: 28),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    'স্বাগতম',
                    style: GoogleFonts.poppins(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Chip(
                    label: Text(
                      'নমুনা ডেটা · Sample data',
                      style: TextStyle(fontSize: 9),
                    ),
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                  ),
                ],
              ),
              Row(
                children: [
                  const Icon(Icons.location_on,
                      color: Colors.white70, size: 14),
                  const SizedBox(width: 3),
                  Text(
                    'Mirpur-1, Dhaka',
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      color: Colors.white70,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const Spacer(),
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.notifications_outlined,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              if (_notificationCount > 0)
                Positioned(
                  right: -3,
                  top: -5,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                    decoration: BoxDecoration(
                      color: AppColors.danger,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Text(
                      '$_notificationCount',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildInfoBanner() {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 11, 10, 11),
      decoration: BoxDecoration(
        color: AppColors.warningLight,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFFFE0B2)),
      ),
      child: Row(
        children: [
          const Icon(Icons.warning_amber_rounded,
              color: Color(0xFFE65100), size: 25),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'স্বাস্থ্য সতর্কতা (ডেমো)',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'এলাকাভিত্তিক রোগ সতর্কতা ভবিষ্যতে এখানে দেখা যাবে। এটি একটি নমুনা প্রদর্শনী।',
                  style: GoogleFonts.poppins(
                    fontSize: 10,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          GestureDetector(
            onTap: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('এই ফিচারটি শীঘ্রই আসছে')),
              );
            },
            child: Text(
              'বিস্তারিত →',
              style: GoogleFonts.poppins(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: const Color(0xFFE65100),
              ),
            ),
          ),
          IconButton(
            onPressed: () => setState(() => _showInfoBanner = false),
            icon: const Icon(Icons.close, size: 16),
            color: AppColors.textSecondary,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: TextField(
        readOnly: true,
        onTap: _showComingSoon,
        decoration: InputDecoration(
          hintText: 'ডাক্তার বা ওষুধ খুঁজুন...',
          hintStyle: GoogleFonts.poppins(
            color: AppColors.textHint,
            fontSize: 14,
          ),
          prefixIcon: const Icon(
            Icons.search,
            color: AppColors.textSecondary,
          ),
          suffixIcon: GestureDetector(
            onTap: _showComingSoon,
            child: const Icon(
              Icons.mic_none,
              color: AppColors.primary,
            ),
          ),
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 14,
          ),
        ),
      ),
    );
  }

  Widget _buildQuickActionsHeader() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            const Icon(Icons.grid_view_rounded,
                color: AppColors.primary, size: 18),
            const SizedBox(width: 7),
            Text(
              'দ্রুত সেবা',
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
        Text(
          '৬টি সার্ভিস',
          style: GoogleFonts.poppins(
            fontSize: 12,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _buildQuickActions() {
    final actions = [
      {
        'icon': Icons.medical_services,
        'label': 'ডাক্তার',
        'color': AppColors.primary,
        'bg': AppColors.primaryLight,
        'onTap': () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const DoctorScreen(),
              ),
            ),
      },
      {
        'icon': Icons.medication,
        'label': 'ওষুধ',
        'color': AppColors.purple,
        'bg': const Color(0xFFF3E5F5),
        'onTap': () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const MedicineFinderScreen(),
              ),
            ),
      },
      {
        'icon': Icons.emergency,
        'label': 'জরুরি SOS',
        'color': AppColors.danger,
        'bg': AppColors.dangerLight,
        'onTap': () async {
          await showDialog<void>(
            context: context,
            builder: (dialogContext) => AlertDialog(
              title: const Text('জরুরি SOS'),
              content: const Text('Call emergency services now?'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () async {
                    Navigator.of(dialogContext).pop();
                    await launchUrl(
                      Uri(scheme: 'tel', path: '999'),
                    );
                  },
                  child: const Text('Call 999'),
                ),
              ],
            ),
          );
        },
      },
      {
        'icon': Icons.qr_code_scanner,
        'label': 'Scan',
        'color': AppColors.teal,
        'bg': const Color(0xFFE0F2F1),
        'onTap': () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const MedicineScannerScreen(),
              ),
            ),
      },
      {
        'icon': Icons.receipt_long_outlined,
        'label': 'Prescription',
        'color': AppColors.success,
        'bg': AppColors.successLight,
        'onTap': () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => const PrescriptionScanDemoScreen(),
            ),
          );
        },
      },
      {
        'icon': Icons.smart_toy_outlined,
        'label': 'AI চেক',
        'color': AppColors.teal,
        'bg': const Color(0xFFE0F2F1),
        'onTap': () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const SymptomCheckerScreen(),
              ),
            ),
      },
    ];

    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      childAspectRatio: 0.98,
      padding: EdgeInsets.zero,
      children: actions.map((action) {
        return GestureDetector(
          onTap: action['onTap'] as VoidCallback,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.06),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: action['bg'] as Color,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        action['icon'] as IconData,
                        color: action['color'] as Color,
                        size: 20,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      action['label'] as String,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 10,
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              if (action['label'] == 'জরুরি SOS')
                Positioned(
                  right: 7,
                  top: 7,
                  child: Container(
                    width: 10,
                    height: 10,
                    decoration: const BoxDecoration(
                      color: AppColors.danger,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              if (action['label'] == 'AI চেক')
                Positioned(
                  right: 6,
                  top: 5,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.warning,
                      borderRadius: BorderRadius.circular(7),
                    ),
                    child: const Text(
                      'New',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 7,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      }).toList(),
    );
  }

  void _showComingSoon() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('শীঘ্রই আসছে')),
    );
  }

  Widget _buildPharmacySectionHeader() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            const Icon(Icons.local_pharmacy_outlined,
                color: AppColors.teal, size: 18),
            const SizedBox(width: 6),
            Text(
              'কাছের Pharmacy',
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(width: 7),
            Text(
              'রিয়েল-টাইম স্টক',
              style: GoogleFonts.poppins(
                fontSize: 10,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
        GestureDetector(
          onTap: () => _showComingSoon(),
          child: Text(
            'সব দেখুন',
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: AppColors.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDoctorSection() {
    const doctors = [
      {
        'name': 'ডা. নমুনা ইসলাম',
        'specialty': 'সাধারণ',
        'hospital': 'নমুনা মেডিকেল',
        'experience': '১২ বছর',
        'rating': 4.8,
        'fee': 800,
        'available': true,
        'icon': '🫀',
      },
      {
        'name': 'ডা. নমুনা বেগম',
        'specialty': 'সাধারণ স্ত্রীরোগ',
        'hospital': 'নমুনা হাসপাতাল',
        'experience': '১০ বছর',
        'rating': 4.9,
        'fee': 1000,
        'available': true,
        'icon': '👩‍⚕️',
      },
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Text(
                  'কাছের ডাক্তার',
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.warningLight,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Text(
                    'Sample data',
                    style: TextStyle(
                      color: Color(0xFFE65100),
                      fontSize: 9,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            GestureDetector(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const DoctorScreen()),
              ),
              child: Text(
                'সব দেখুন',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  color: AppColors.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ...doctors.map(_buildDoctorCard),
      ],
    );
  }

  Widget _buildDoctorCard(Map<String, Object> doctor) {
    final name = doctor['name']! as String;
    final initials = name
        .replaceFirst('Dr. ', '')
        .split(' ')
        .where((part) => part.isNotEmpty)
        .map((part) => part[0])
        .take(2)
        .join();

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 25,
            backgroundColor: AppColors.primaryLight,
            child: Text(
              initials,
              style: GoogleFonts.poppins(
                color: AppColors.primaryDark,
                fontSize: 15,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        doctor['name']! as String,
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppColors.successLight,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        'উপলব্ধ',
                        style: GoogleFonts.poppins(
                          fontSize: 8,
                          color: AppColors.success,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.primaryLight,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        doctor['specialty'] == 'Cardiologist'
                            ? Icons.favorite
                            : Icons.medical_services,
                        size: 11,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        doctor['specialty']! as String,
                        style: GoogleFonts.poppins(
                          fontSize: 9,
                          color: AppColors.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  doctor['hospital']! as String,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 10,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(Icons.star, size: 13, color: Color(0xFFFFB300)),
                    const SizedBox(width: 2),
                    Text(
                      '${doctor['rating']}',
                      style: GoogleFonts.poppins(
                          fontSize: 10, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(width: 8),
                    const Icon(Icons.payments_outlined,
                        size: 12, color: AppColors.textSecondary),
                    const SizedBox(width: 2),
                    Text(
                      '${_toBengaliNumerals(doctor['fee']! as int)}৳',
                      style: GoogleFonts.poppins(
                          fontSize: 10, color: AppColors.textSecondary),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      doctor['experience']! as String,
                      style: GoogleFonts.poppins(
                          fontSize: 10, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            decoration: BoxDecoration(
              color: AppColors.primaryDark,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Text(
              'বুক',
              style: TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPharmacyContent() {
    if (_isLoadingPharmacies) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      );
    }

    if (_pharmacyError != null) {
      return Text(
        'Could not load pharmacies',
        style: GoogleFonts.poppins(
          color: AppColors.danger,
          fontSize: 14,
        ),
      );
    }

    if (_pharmacies.isEmpty) {
      return Text(
        'No pharmacies found nearby',
        style: GoogleFonts.poppins(
          color: AppColors.textSecondary,
          fontSize: 14,
        ),
      );
    }

    return SizedBox(
      height: 42,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _pharmacies.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) => _buildPharmacyCard(_pharmacies[index]),
      ),
    );
  }

  String _toBengaliNumerals(int value) {
    const digits = '০১২৩৪৫৬৭৮৯';
    return value
        .toString()
        .split('')
        .map((digit) => digits[int.parse(digit)])
        .join();
  }

  Widget _buildPharmacyCard(PharmacyModel pharmacy) {
    final distance = pharmacy.distanceKm != null
        ? '${pharmacy.distanceKm!.toStringAsFixed(1)} km'
        : 'Nearby';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color:
            pharmacy.isActive ? AppColors.successLight : AppColors.dangerLight,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.circle,
            size: 8,
            color: pharmacy.isActive ? AppColors.success : AppColors.danger,
          ),
          const SizedBox(width: 5),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 170),
            child: Text(
              '${pharmacy.name} ($distance)',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.poppins(
                fontSize: 11,
                color: pharmacy.isActive
                    ? AppColors.success
                    : AppColors.dangerDark,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

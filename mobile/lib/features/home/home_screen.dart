import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/services/pharmacy_service.dart';
import '../../shared/theme/app_colors.dart';
import '../scanner/medicine_scanner_screen.dart';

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
              _buildHeader(),
              const SizedBox(height: 20),
              _buildSearchBar(),
              const SizedBox(height: 24),
              _buildQuickActions(),
              const SizedBox(height: 24),
              _buildSectionTitle('Nearby Pharmacies'),
              const SizedBox(height: 12),
              _buildPharmacyContent(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'HealthBridge BD',
              style: GoogleFonts.poppins(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: AppColors.primary,
              ),
            ),
            Text(
              'ডাক্তার খুঁজুন | ওষুধ খুঁজুন | সুস্থ থাকুন',
              style: GoogleFonts.poppins(
                fontSize: 11,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
        Stack(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.primaryLight,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.notifications_outlined,
                color: AppColors.primary,
                size: 20,
              ),
            ),
            Positioned(
              right: 6,
              top: 6,
              child: Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: AppColors.danger,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSearchBar() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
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
        decoration: InputDecoration(
          hintText: 'Search medicines, doctors...',
          hintStyle: GoogleFonts.poppins(
            color: AppColors.textHint,
            fontSize: 14,
          ),
          prefixIcon: const Icon(
            Icons.search,
            color: AppColors.textSecondary,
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

  Widget _buildQuickActions() {
    final actions = [
      {
        'icon': Icons.medication,
        'label': 'Find\nMedicine',
        'color': AppColors.primary,
        'bg': AppColors.primaryLight,
      },
      {
        'icon': Icons.qr_code_scanner,
        'label': 'Scan\nMedicine',
        'color': AppColors.teal,
        'bg': const Color(0xFFE0F2F1),
      },
      {
        'icon': Icons.medical_services,
        'label': 'Find\nDoctor',
        'color': AppColors.purple,
        'bg': const Color(0xFFF3E5F5),
      },
      {
        'icon': Icons.emergency,
        'label': 'Emergency\nSOS',
        'color': AppColors.danger,
        'bg': AppColors.dangerLight,
      },
    ];

    return Row(
      children: actions.map((action) {
        return Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: GestureDetector(
              onTap: action['label'] == 'Scan\nMedicine'
                  ? () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const MedicineScannerScreen(),
                        ),
                      )
                  : () {},
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 14),
                decoration: BoxDecoration(
                  color: action['bg'] as Color,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      action['icon'] as IconData,
                      color: action['color'] as Color,
                      size: 26,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      action['label'] as String,
                      textAlign: TextAlign.center,
                      style: GoogleFonts.poppins(
                        fontSize: 10,
                        color: action['color'] as Color,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: GoogleFonts.poppins(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
        Text(
          'See all',
          style: GoogleFonts.poppins(
            fontSize: 12,
            color: AppColors.primary,
          ),
        ),
      ],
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

    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _pharmacies.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, index) => _buildPharmacyCard(_pharmacies[index]),
    );
  }

  Widget _buildPharmacyCard(PharmacyModel pharmacy) {
    final distance = pharmacy.distanceKm != null
        ? '${pharmacy.distanceKm!.toStringAsFixed(1)} km'
        : 'Nearby';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.primaryLight,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.local_pharmacy,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  pharmacy.name,
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  '${pharmacy.area ?? 'Dhaka'} • $distance',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 4,
            ),
            decoration: BoxDecoration(
              color: pharmacy.isActive
                  ? AppColors.successLight
                  : const Color(0xFFFAFAFA),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              pharmacy.isActive ? 'Open' : 'Closed',
              style: GoogleFonts.poppins(
                fontSize: 11,
                color: pharmacy.isActive
                    ? AppColors.success
                    : AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

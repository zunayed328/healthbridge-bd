import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/demo_service.dart';
import '../../core/services/global_search_service.dart';
import '../../core/services/pharmacy_service.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/widgets/list_state.dart';
import '../../shared/localization/app_locale_controller.dart';
import '../../shared/localization/app_strings.dart';
import '../doctor/doctor_screen.dart';
import '../medicine_finder/medicine_finder_screen.dart';
import '../prescription/prescription_scan_demo_screen.dart';
import '../scanner/medicine_scanner_screen.dart';
import '../symptom_checker/symptom_checker_screen.dart';
import '../notifications/notifications_screen.dart';
import '../appointments/appointments_screen.dart';
import '../sos/sos_screen.dart';
import '../orders/orders_screen.dart';
import '../payments/payment_history_screen.dart';
import '../health_records/health_records_screen.dart';
import '../sos/blood_request_screen.dart';
import '../pharmacy/nearby_pharmacies_screen.dart';
import '../search/global_search_screen.dart';
import '../ai_assistant/health_assistant_screen.dart';
import '../prescriptions/prescriptions_screen.dart';

class HomeScreen extends StatefulWidget {
  final PharmacyService? pharmacyService;
  final DemoService? demoService;
  final GlobalSearchService? searchService;

  const HomeScreen({
    super.key,
    this.pharmacyService,
    this.demoService,
    this.searchService,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final _pharmacyService = widget.pharmacyService ?? PharmacyService();
  late final _demoService = widget.demoService ?? DemoService();
  final _authService = AuthService();
  late final _searchService = widget.searchService ?? GlobalSearchService();
  Map<String, dynamic> _userProfile = {};
  List<PharmacyModel> _pharmacies = [];
  bool _isLoadingPharmacies = false;
  String? _pharmacyError;
  bool _showInfoBanner = true;
  int _unreadNotificationCount = 0;
  bool _notificationCountFailed = false;

  Future<void> _toggleLanguage() async {
    final nextLanguage = appLocaleController.languageCode == 'bn' ? 'en' : 'bn';
    try {
      await appLocaleController.setLanguage(
        nextLanguage,
        service: _demoService,
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('ভাষা এই ডিভাইসে সংরক্ষিত; সার্ভার আপডেট হয়নি'),
        ),
      );
    }
  }

  @override
  void initState() {
    super.initState();
    _userProfile = AuthService.profile.value ?? {};
    AuthService.profile.addListener(_onProfileChanged);
    _loadUserProfile();
    _loadPharmacies();
    _loadUnreadNotificationCount();
  }

  void _onProfileChanged() {
    if (!mounted) return;
    setState(() => _userProfile = AuthService.profile.value ?? {});
  }

  @override
  void dispose() {
    AuthService.profile.removeListener(_onProfileChanged);
    super.dispose();
  }

  Future<void> _loadUserProfile() async {
    try {
      final profile = await _authService.getMe();
      if (!mounted) return;
      setState(() => _userProfile = profile);
    } catch (_) {
      // Keep the generic greeting when the account profile is unavailable.
    }
  }

  Widget _profileAvatar({double radius = 25}) {
    final avatarUrl =
        AuthService.mediaUrl(_userProfile['avatar_url']?.toString());
    return CircleAvatar(
      radius: radius,
      backgroundColor: AppColors.primaryLight,
      child: avatarUrl == null
          ? Icon(Icons.person_outline,
              color: AppColors.primary, size: radius * 1.12)
          : ClipOval(
              child: Image.network(
                avatarUrl,
                width: radius * 2,
                height: radius * 2,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Icon(
                  Icons.person_outline,
                  color: AppColors.primary,
                  size: radius * 1.12,
                ),
              ),
            ),
    );
  }

  Future<void> _loadUnreadNotificationCount() async {
    try {
      final count = await _demoService.getUnreadNotificationCount();
      if (!mounted) return;
      setState(() {
        _unreadNotificationCount = count;
        _notificationCountFailed = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _notificationCountFailed = true);
    }
  }

  Future<void> _openNotifications() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => NotificationsScreen(service: _demoService),
      ),
    );
    if (mounted) _loadUnreadNotificationCount();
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
              AppStrings.text(context, 'home.title'),
              style: GoogleFonts.poppins(
                fontSize: 11,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
        const Spacer(),
        IconButton(
          tooltip: _notificationCountFailed
              ? 'Could not load unread notification count'
              : 'Notifications',
          onPressed: _openNotifications,
          icon: Badge(
            isLabelVisible: _unreadNotificationCount > 0,
            label: Text(
              _unreadNotificationCount > 99
                  ? '99+'
                  : '$_unreadNotificationCount',
            ),
            child: const Icon(
              Icons.notifications_none_outlined,
              color: AppColors.textPrimary,
              size: 22,
            ),
          ),
        ),
        const SizedBox(width: 12),
        GestureDetector(
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => const AppointmentsScreen(),
            ),
          ),
          child: _profileAvatar(radius: 16),
        ),
        const SizedBox(width: 10),
        GestureDetector(
          onTap: _toggleLanguage,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: Text(
              appLocaleController.languageCode == 'bn' ? 'BN | EN' : 'EN | BN',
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
          _profileAvatar(),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                (_userProfile['full_name']?.toString().trim().isNotEmpty ??
                        false)
                    ? _userProfile['full_name'].toString()
                    : AppStrings.text(context, 'home.greeting'),
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              Row(
                children: [
                  const Icon(Icons.location_on,
                      color: Colors.white70, size: 14),
                  const SizedBox(width: 3),
                  Text(
                    'অবস্থান নমুনা · Sample location',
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
                  'নমুনা সতর্কতা · Sample notice',
                  style: GoogleFonts.poppins(
                    fontSize: 10,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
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
        onTap: _openGlobalSearch,
        decoration: InputDecoration(
          hintText: AppStrings.text(context, 'home.search'),
          hintStyle: GoogleFonts.poppins(
            color: AppColors.textHint,
            fontSize: 14,
          ),
          prefixIcon: const Icon(
            Icons.search,
            color: AppColors.textSecondary,
          ),
          suffixIcon: const Icon(Icons.search, color: AppColors.primary),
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
              AppStrings.text(context, 'home.quick_services'),
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
        Text(
          AppStrings.text(context, 'home.count'),
          style: GoogleFonts.poppins(
            fontSize: 12,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _buildQuickActions() {
    final actions = <({
      String label,
      IconData icon,
      Color color,
      Color background,
      Widget page
    })>[
      (
        label: 'AI health assistant',
        icon: Icons.chat_bubble_outline,
        color: AppColors.teal,
        background: const Color(0xFFE0F2F1),
        page: const HealthAssistantScreen()
      ),
      (
        label: 'home.doctors',
        icon: Icons.medical_services,
        color: AppColors.primary,
        background: AppColors.primaryLight,
        page: const DoctorScreen()
      ),
      (
        label: 'E-prescriptions',
        icon: Icons.medical_information_outlined,
        color: AppColors.success,
        background: AppColors.successLight,
        page: const PrescriptionsScreen()
      ),
      (
        label: 'home.medicine',
        icon: Icons.medication,
        color: AppColors.purple,
        background: const Color(0xFFF3E5F5),
        page: const MedicineFinderScreen()
      ),
      (
        label: 'home.sos',
        icon: Icons.emergency,
        color: AppColors.danger,
        background: AppColors.dangerLight,
        page: const SosScreen()
      ),
      (
        label: 'home.scan',
        icon: Icons.qr_code_scanner,
        color: AppColors.teal,
        background: const Color(0xFFE0F2F1),
        page: const MedicineScannerScreen()
      ),
      (
        label: 'home.prescription',
        icon: Icons.receipt_long_outlined,
        color: AppColors.success,
        background: AppColors.successLight,
        page: const PrescriptionScanDemoScreen()
      ),
      (
        label: 'home.symptoms',
        icon: Icons.smart_toy_outlined,
        color: AppColors.teal,
        background: const Color(0xFFE0F2F1),
        page: const SymptomCheckerScreen()
      ),
      (
        label: 'home.orders',
        icon: Icons.shopping_bag_outlined,
        color: AppColors.primary,
        background: AppColors.primaryLight,
        page: OrdersScreen(service: _demoService)
      ),
      (
        label: 'home.payments',
        icon: Icons.receipt_long,
        color: AppColors.purple,
        background: const Color(0xFFF3E5F5),
        page: PaymentHistoryScreen(service: _demoService)
      ),
      (
        label: 'home.records',
        icon: Icons.folder_outlined,
        color: AppColors.teal,
        background: const Color(0xFFE0F2F1),
        page: HealthRecordsScreen(service: _demoService)
      ),
      (
        label: 'home.blood',
        icon: Icons.bloodtype_outlined,
        color: AppColors.danger,
        background: AppColors.dangerLight,
        page: BloodRequestScreen(service: _demoService)
      ),
      (
        label: 'home.appointments',
        icon: Icons.event_note_outlined,
        color: AppColors.primary,
        background: AppColors.primaryLight,
        page: AppointmentsScreen(service: _demoService)
      ),
    ];

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          itemCount: actions.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            mainAxisExtent: 112,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
          ),
          itemBuilder: (context, index) {
            final action = actions[index];
            return Card(
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: ValueKey(action.label),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => action.page),
                ),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 9),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CircleAvatar(
                        radius: 22,
                        backgroundColor: action.background,
                        child: Icon(action.icon, color: action.color, size: 22),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        AppStrings.text(context, action.label),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  void _openGlobalSearch() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => GlobalSearchScreen(service: _searchService),
      ),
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
              'মানচিত্রের তথ্য · Map listings',
              style: GoogleFonts.poppins(
                fontSize: 10,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
        GestureDetector(
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const NearbyPharmaciesScreen(),
            ),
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
    );
  }

  Widget _buildPharmacyContent() {
    return ListStateView(
      loading: _isLoadingPharmacies,
      error: _pharmacyError,
      isEmpty: !_isLoadingPharmacies &&
          _pharmacyError == null &&
          _pharmacies.isEmpty,
      onRetry: _loadPharmacies,
      emptyMessage: 'No pharmacies found nearby',
      child: SizedBox(
        height: 42,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: _pharmacies.length,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (context, index) =>
              _buildPharmacyCard(_pharmacies[index]),
        ),
      ),
    );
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

import 'dart:async';

import 'package:flutter/material.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/demo_service.dart';
import '../../core/services/global_search_service.dart';
import '../../core/services/pharmacy_service.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/widgets/desktop_shell.dart';
import '../../shared/widgets/glass_components.dart';
import '../../shared/widgets/list_state.dart';
import '../../shared/widgets/responsive_layout.dart';
import '../../shared/widgets/service_tile.dart';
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
import '../reminders/medicine_reminder_screen.dart';
import '../activity/my_activity_screen.dart';
import '../../shared/localization/tr.dart';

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
  Timer? _notificationTimer;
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
        SnackBar(
          content: Text(tr('ভাষা এই ডিভাইসে সংরক্ষিত; সার্ভার আপডেট হয়নি', 'Language saved on this device; the server was not updated')),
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
    _notificationTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted && Visibility.of(context)) _loadUnreadNotificationCount();
    });
  }

  void _onProfileChanged() {
    if (!mounted) return;
    setState(() => _userProfile = AuthService.profile.value ?? {});
  }

  @override
  void dispose() {
    _notificationTimer?.cancel();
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

  Widget _profileAvatar({double radius = 24}) {
    final avatarUrl =
        AuthService.mediaUrl(_userProfile['avatar_url']?.toString());
    return GlassAvatar(
      imageUrl: avatarUrl,
      radius: radius,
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
      final pharmacies = await _pharmacyService
          .getNearbyPharmacies()
          .timeout(const Duration(seconds: 6));
      if (!mounted) return;
      setState(() {
        _pharmacies = pharmacies;
        _pharmacyError = null;
      });
    } catch (_) {
      final fallback = await _pharmacyService.getCachedOrSeededPharmacies();
      if (!mounted) return;
      setState(() {
        _pharmacies = fallback;
        _pharmacyError = null;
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
      body: ResponsivePageContainer(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildTopBar(),
                const SizedBox(height: 14),
                _buildHeroOverview(),
                const SizedBox(height: 16),
                if (_showInfoBanner) ...[
                  _buildEmergencyBanner(),
                  const SizedBox(height: 18),
                ],
                _buildQuickActionsHeader(),
                const SizedBox(height: 12),
                _buildQuickActions(),
                const SizedBox(height: 24),
                _buildPharmacySectionHeader(),
                const SizedBox(height: 12),
                _buildPharmacyContent(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [AppColors.primaryTeal, AppColors.emeraldAccent],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(13),
            boxShadow: [
              BoxShadow(
                color: AppColors.primaryTeal.withValues(alpha: 0.24),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: const Icon(
            Icons.health_and_safety_rounded,
            color: Colors.white,
            size: 22,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'HEALTHBRIDGE BD',
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.4,
                  color: isDark ? Colors.white : AppColors.primaryTealDark,
                ),
              ),
              Text(
                AppStrings.text(context, 'home.title'),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: isDark ? Colors.white70 : AppColors.slateMuted,
                ),
              ),
            ],
          ),
        ),
        GlassCard(
          padding: EdgeInsets.zero,
          borderRadius: 14,
          onTap: _openNotifications,
          child: Padding(
            padding: const EdgeInsets.all(9),
            child: Tooltip(
              message: _notificationCountFailed
                  ? tr('নোটিফিকেশনের সংখ্যা লোড করা যায়নি', 'Could not load unread notification count')
                  : tr('নোটিফিকেশন', 'Notifications'),
              child: Badge(
                isLabelVisible: _unreadNotificationCount > 0,
                label: Text(
                  _unreadNotificationCount > 99
                      ? '99+'
                      : '$_unreadNotificationCount',
                ),
                child: Icon(
                  Icons.notifications_none_rounded,
                  color: isDark ? Colors.white : AppColors.slateInk,
                  size: 21,
                ),
              ),
            ),
          ),
        ),
        // The desktop top bar already has a language switch.
        if (!DesktopShellScope.contains(context)) ...[
          const SizedBox(width: 8),
          GlassCard(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
            borderRadius: 999,
            onTap: _toggleLanguage,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.translate_rounded,
                  size: 14,
                  color: isDark ? const Color(0xFF2DD4BF) : AppColors.primaryTeal,
                ),
                const SizedBox(width: 5),
                Text(
                  isBengaliApp ? 'EN' : 'বাংলা',
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white : AppColors.slateInk,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildHeroOverview() {
    final theme = Theme.of(context);
    final fullName = _userProfile['full_name']?.toString().trim() ?? '';
    final greetingTitle = fullName.isNotEmpty
        ? fullName
        : AppStrings.text(context, 'home.greeting');
    final isBengali = appLocaleController.languageCode == 'bn';

    return LiquidWaveHeader(
      borderRadius: 24,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GlassCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            borderRadius: 18,
            tintColor: Colors.white.withValues(alpha: 0.16),
            borderColor: Colors.white.withValues(alpha: 0.32),
            shadows: const [],
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const AppointmentsScreen(),
              ),
            ),
            child: Row(
              children: [
                _profileAvatar(radius: 23),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        greetingTitle,
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          const Icon(
                            Icons.favorite_rounded,
                            color: Colors.white70,
                            size: 14,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              tr('আপনার স্বাস্থ্য আমাদের দায়িত্ব', 'Your health is our responsibility'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: Colors.white.withValues(alpha: 0.88),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                StatusPillBadge.verified(
                  label: isBengali ? 'সক্রিয়' : 'Active',
                  compact: true,
                  foregroundColor: Colors.white,
                  backgroundColor: Colors.white.withValues(alpha: 0.18),
                  borderColor: Colors.white.withValues(alpha: 0.35),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _buildSearchBar(),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return GlassCard(
      padding: EdgeInsets.zero,
      borderRadius: 28,
      tintColor: isDark
          ? AppColors.darkSurface.withValues(alpha: 0.86)
          : Colors.white.withValues(alpha: 0.90),
      borderColor: Colors.white.withValues(alpha: 0.55),
      shadows: [
        BoxShadow(
          color: AppColors.slateInk.withValues(alpha: 0.08),
          blurRadius: 16,
          offset: const Offset(0, 6),
        ),
      ],
      child: TextField(
        readOnly: true,
        onTap: _openGlobalSearch,
        decoration: InputDecoration(
          filled: false,
          hintText: AppStrings.text(context, 'home.search'),
          hintStyle: theme.textTheme.bodyMedium?.copyWith(
            color: isDark ? Colors.white60 : AppColors.slateMuted,
          ),
          prefixIcon: Icon(
            Icons.search_rounded,
            color: isDark ? const Color(0xFF2DD4BF) : AppColors.primaryTeal,
          ),
          suffixIcon: Container(
            margin: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: AppColors.primaryTeal.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Icon(
              Icons.arrow_forward_rounded,
              size: 18,
              color: isDark ? const Color(0xFF2DD4BF) : AppColors.primaryTeal,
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

  Widget _buildEmergencyBanner() {
    final isBengali = appLocaleController.languageCode == 'bn';
    return GlassNotificationBanner.emergency(
      title: isBengali
          ? 'জরুরি সহায়তা · ৯৯৯ / ১৬২৬৩'
          : 'Emergency Care · 999 / 16263',
      message: isBengali
          ? 'জরুরি চিকিৎসা বা অ্যাম্বুলেন্সের জন্য ৯৯৯ এবং স্বাস্থ্য বাতায়নের জন্য ১৬২৬৩ নম্বরে কল করুন।'
          : 'Call 999 for national emergency & ambulance, or 16263 for 24/7 Shastho Batayon.',
      actionLabel: isBengali ? 'SOS দেখুন' : 'Open SOS',
      onAction: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const SosScreen()),
      ),
      onDismiss: () => setState(() => _showInfoBanner = false),
    );
  }

  Widget _buildQuickActionsHeader() {
    final theme = Theme.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Icon(
              Icons.grid_view_rounded,
              color: AppColors.accentOn(context),
              size: 19,
            ),
            const SizedBox(width: 8),
            Text(
              AppStrings.text(context, 'home.quick_services'),
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        StatusPillBadge(
          label: AppStrings.text(context, 'home.count'),
          type: StatusPillType.verified,
          showDot: false,
          compact: true,
        ),
      ],
    );
  }

  Widget _buildQuickActions() {
    final actions =
        <({String id, String label, IconData icon, Color color, Widget page})>[
      (
        id: 'AI health assistant',
        label: 'home.ai',
        icon: Icons.auto_awesome_rounded,
        color: const Color(0xFF6366F1),
        page: const HealthAssistantScreen(),
      ),
      (
        id: 'home.doctors',
        label: 'home.doctors',
        icon: Icons.medical_services_rounded,
        color: const Color(0xFF2563EB),
        page: const DoctorScreen(),
      ),
      (
        id: 'home.medicine',
        label: 'home.medicine',
        icon: Icons.medication_rounded,
        color: const Color(0xFF0D9488),
        page: const MedicineFinderScreen(),
      ),
      (
        id: 'E-prescriptions',
        label: 'home.eprescriptions',
        icon: Icons.medical_information_outlined,
        color: const Color(0xFF0891B2),
        page: const PrescriptionsScreen(),
      ),
      (
        id: 'home.reminders',
        label: 'home.reminders',
        icon: Icons.alarm_rounded,
        color: const Color(0xFFD97706),
        page: const MedicineReminderScreen(),
      ),
      (
        id: 'home.activity',
        label: 'home.activity',
        icon: Icons.history_rounded,
        color: const Color(0xFF475569),
        page: const MyActivityScreen(),
      ),
      (
        id: 'home.sos',
        label: 'home.sos',
        icon: Icons.emergency_rounded,
        color: const Color(0xFFDC2626),
        page: const SosScreen(),
      ),
      (
        id: 'home.scan',
        label: 'home.scan',
        icon: Icons.qr_code_scanner_rounded,
        color: const Color(0xFF14B8A6),
        page: const MedicineScannerScreen(),
      ),
      (
        id: 'home.prescription',
        label: 'home.prescription',
        icon: Icons.receipt_long_outlined,
        color: const Color(0xFF0284C7),
        page: const PrescriptionScanDemoScreen(),
      ),
      (
        id: 'home.symptoms',
        label: 'home.symptoms',
        icon: Icons.monitor_heart_outlined,
        color: const Color(0xFF9333EA),
        page: const SymptomCheckerScreen(),
      ),
      (
        id: 'home.orders',
        label: 'home.orders',
        icon: Icons.shopping_bag_outlined,
        color: const Color(0xFF0F766E),
        page: OrdersScreen(service: _demoService),
      ),
      (
        id: 'home.payments',
        label: 'home.payments',
        icon: Icons.payments_outlined,
        color: const Color(0xFF4F46E5),
        page: PaymentHistoryScreen(service: _demoService),
      ),
      (
        id: 'home.records',
        label: 'home.records',
        icon: Icons.folder_shared_outlined,
        color: const Color(0xFF16A34A),
        page: HealthRecordsScreen(service: _demoService),
      ),
      (
        id: 'home.blood',
        label: 'home.blood',
        icon: Icons.bloodtype_outlined,
        color: const Color(0xFFE11D48),
        page: BloodRequestScreen(service: _demoService),
      ),
      (
        id: 'home.appointments',
        label: 'home.appointments',
        icon: Icons.event_note_outlined,
        color: const Color(0xFF0369A1),
        page: AppointmentsScreen(service: _demoService),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 720 ? 5 : 3;
        return Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: columns == 5 ? 920 : 520,
            ),
            child: GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              // Room for the shadow and the lift of a hovered card.
              padding: const EdgeInsets.symmetric(vertical: 4),
              itemCount: actions.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                mainAxisExtent: 116,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
              ),
              itemBuilder: (context, index) {
                final action = actions[index];
                return ServiceTile(
                  key: ValueKey(action.id),
                  label: AppStrings.text(context, action.label),
                  icon: action.icon,
                  color: action.color,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => action.page),
                  ),
                );
              },
            ),
          ),
        );
      },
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
    final theme = Theme.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Row(
            children: [
              Icon(
                Icons.local_pharmacy_outlined,
                color: AppColors.accentOn(context),
                size: 19,
              ),
              const SizedBox(width: 6),
              Text(
                tr('কাছের ফার্মেসি', 'Nearby pharmacies'),
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  tr('মানচিত্রের তথ্য', 'Map listings'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall,
                ),
              ),
            ],
          ),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const NearbyPharmaciesScreen(),
            ),
          ),
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: Text(tr('সব দেখুন', 'See all')),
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
      emptyMessage: tr('কাছে কোনো ফার্মেসি পাওয়া যায়নি', 'No pharmacies found nearby'),
      child: SizedBox(
        height: 44,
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
        ? tr('${pharmacy.distanceKm!.toStringAsFixed(1)} কিমি', '${pharmacy.distanceKm!.toStringAsFixed(1)} km')
        : tr('কাছাকাছি', 'Nearby');

    return StatusPillBadge(
      label: '${serverText(pharmacy.name)} ($distance)',
      type: pharmacy.isActive
          ? StatusPillType.inStock
          : StatusPillType.outOfStock,
    );
  }
}

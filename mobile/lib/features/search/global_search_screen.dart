import 'dart:async';

import 'package:flutter/material.dart';
import '../../shared/widgets/glass_components.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/services/demo_service.dart';
import '../../core/services/global_search_service.dart';
import '../../core/services/medicine_service.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/widgets/list_state.dart';
import '../../shared/localization/tr.dart';
import '../doctor/doctor_profile_screen.dart';
import '../medicine_finder/medicine_details_screen.dart';
import '../pharmacy/pharmacy_inventory_screen.dart';

class GlobalSearchScreen extends StatefulWidget {
  final GlobalSearchService? service;

  const GlobalSearchScreen({super.key, this.service});

  @override
  State<GlobalSearchScreen> createState() => _GlobalSearchScreenState();
}

class _GlobalSearchScreenState extends State<GlobalSearchScreen>
    with SingleTickerProviderStateMixin {
  static const _recentSearchesKey = 'global_search_recent_queries';
  late final GlobalSearchService _service =
      widget.service ?? GlobalSearchService();
  final _queryController = TextEditingController();
  List<String> _recentSearches = [];
  GlobalSearchResults? _results;
  bool _loading = false;
  String? _error;
  int _requestId = 0;
  Timer? _typing;
  late final _tabs = TabController(length: 3, vsync: this);

  @override
  void initState() {
    super.initState();
    _loadRecentSearches();
  }

  Future<void> _loadRecentSearches() async {
    final preferences = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _recentSearches =
          preferences.getStringList(_recentSearchesKey) ?? <String>[];
    });
  }

  /// Results appear while typing, shortly after the last letter.
  void _onTyped(String text) {
    _typing?.cancel();
    final query = text.trim();
    if (query.length < 2) {
      _requestId++;
      setState(() {
        _results = null;
        _loading = false;
        _error = null;
      });
      return;
    }
    _typing = Timer(const Duration(milliseconds: 300), () => _run(query));
  }

  Future<void> _search([String? requestedQuery]) async {
    final query = (requestedQuery ?? _queryController.text).trim();
    if (query.isEmpty) return;
    _typing?.cancel();
    if (_queryController.text != query) _queryController.text = query;
    if (await _run(query)) await _remember(query);
  }

  Future<bool> _run(String query) async {
    final requestId = ++_requestId;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await _service.search(query);
      if (!mounted || requestId != _requestId) return false;
      setState(() {
        _results = results;
        _loading = false;
      });
      _showFirstTabWithResults(results);
      return true;
    } catch (error) {
      if (!mounted || requestId != _requestId) return false;
      setState(() {
        _error = error.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
      return false;
    }
  }

  void _showFirstTabWithResults(GlobalSearchResults results) {
    final sizes = [
      results.doctors.length,
      results.medicines.length,
      results.pharmacies.length,
    ];
    if (sizes[_tabs.index] > 0) return;
    final first = sizes.indexWhere((size) => size > 0);
    if (first >= 0) _tabs.animateTo(first);
  }

  Future<void> _remember(String query) async {
    final recents = [
      query,
      ..._recentSearches.where(
        (item) => item.toLowerCase() != query.toLowerCase(),
      ),
    ].take(8).toList();
    final preferences = await SharedPreferences.getInstance();
    await preferences.setStringList(_recentSearchesKey, recents);
    if (mounted) setState(() => _recentSearches = recents);
  }

  void _open(String category, Map<String, dynamic> item) {
    final query = _queryController.text.trim();
    if (query.isNotEmpty) _remember(query);
    final screen = switch (category) {
      'doctors' => DoctorProfileScreen(
          doctor: DemoDoctor.fromJson(item),
          service: DemoService(),
        ),
      'medicines' => MedicineDetailsScreen(
          medicine: MedicineModel.fromJson(item),
        ),
      _ => PharmacyInventoryScreen(
          pharmacyId: item['id']?.toString() ?? '',
          pharmacyName: serverText(item['name']),
        ),
    };
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
  }

  @override
  void dispose() {
    _requestId++;
    _typing?.cancel();
    _tabs.dispose();
    _queryController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final counts = _results?.counts ?? const <String, int>{};
    return Scaffold(
      appBar: AppBar(
        leading: const HealthBridgeBackButton(),
        title: Text(tr('অনুসন্ধান', 'Search')),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              key: const ValueKey('global-search-input'),
              controller: _queryController,
              textInputAction: TextInputAction.search,
              autofocus: true,
              onChanged: _onTyped,
              onSubmitted: _search,
              decoration: InputDecoration(
                hintText: tr('ডাক্তার, ওষুধ বা ফার্মেসি খুঁজুন',
                    'Search doctors, medicines or pharmacies'),
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(
                  tooltip: tr('খুঁজুন', 'Search'),
                  onPressed: _search,
                  icon: const Icon(Icons.arrow_forward),
                ),
                border: const OutlineInputBorder(),
              ),
            ),
          ),
          if (_recentSearches.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(tr('সাম্প্রতিক অনুসন্ধান', 'Recent searches')),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    children: _recentSearches
                        .map(
                          (query) => ActionChip(
                            label: Text(query),
                            onPressed: () => _search(query),
                          ),
                        )
                        .toList(),
                  ),
                ],
              ),
            ),
          TabBar(
            controller: _tabs,
            labelColor: AppColors.accentOn(context),
            tabs: [
              Tab(
                  text: tr('ডাক্তার (${counts['doctors'] ?? 0})',
                      'Doctors (${counts['doctors'] ?? 0})')),
              Tab(
                  text: tr('ওষুধ (${counts['medicines'] ?? 0})',
                      'Medicines (${counts['medicines'] ?? 0})')),
              Tab(
                  text: tr('ফার্মেসি (${counts['pharmacies'] ?? 0})',
                      'Pharmacies (${counts['pharmacies'] ?? 0})')),
            ],
          ),
          Expanded(
            child: TabBarView(
              controller: _tabs,
              children: [
                _resultsList('doctors'),
                _resultsList('medicines'),
                _resultsList('pharmacies'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _resultsList(String category) {
    final entries = switch (category) {
      'doctors' => _results?.doctors ?? const <Map<String, dynamic>>[],
      'medicines' => _results?.medicines ?? const <Map<String, dynamic>>[],
      _ => _results?.pharmacies ?? const <Map<String, dynamic>>[],
    };
    return ListStateView(
      loading: _loading && _results == null,
      error: _error,
      isEmpty: !_loading && _error == null && entries.isEmpty,
      onRetry: _search,
      emptyMessage: _results == null
          ? tr(
              'অন্তত দুটি অক্ষর লিখুন, যেমন napa',
              'Type at least two letters, e.g. napa',
            )
          : tr('কিছু পাওয়া যায়নি', 'No results'),
      child: ListView.builder(
        itemCount: entries.length,
        itemBuilder: (context, index) {
          final item = entries[index];
          final title = switch (category) {
            'doctors' => serverText(item['name']),
            'medicines' => item['brand_name']?.toString() ?? '',
            _ => serverText(item['name']),
          };
          final subtitle = switch (category) {
            'doctors' => [item['specialty'], item['hospital']].map(serverText),
            'medicines' =>
              [item['generic_name'], item['strength']].map(serverText),
            _ => [item['area'], item['address']].map(serverText),
          };
          final distance = item['distance_km'];
          return Card(
            child: ListTile(
              key: ValueKey('search-$category-${item['id']}'),
              onTap: () => _open(category, item),
              trailing: const Icon(Icons.chevron_right),
              leading: Icon(
                color: AppColors.accentOn(context),
                category == 'doctors'
                    ? Icons.medical_services_outlined
                    : category == 'medicines'
                        ? Icons.medication_outlined
                        : Icons.local_pharmacy_outlined,
              ),
              title: Text(title),
              subtitle: Text([
                ...subtitle,
                if (distance is num)
                  tr(
                    '${distance.toStringAsFixed(1)} কিমি',
                    '${distance.toStringAsFixed(1)} km',
                  ),
              ].where((part) => part.trim().isNotEmpty).join(' · ')),
            ),
          );
        },
      ),
    );
  }
}

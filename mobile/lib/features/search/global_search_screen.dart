import 'package:flutter/material.dart';
import '../../shared/widgets/glass_components.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/services/global_search_service.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/widgets/list_state.dart';

class GlobalSearchScreen extends StatefulWidget {
  final GlobalSearchService? service;

  const GlobalSearchScreen({super.key, this.service});

  @override
  State<GlobalSearchScreen> createState() => _GlobalSearchScreenState();
}

class _GlobalSearchScreenState extends State<GlobalSearchScreen> {
  static const _recentSearchesKey = 'global_search_recent_queries';
  late final GlobalSearchService _service =
      widget.service ?? GlobalSearchService();
  final _queryController = TextEditingController();
  List<String> _recentSearches = [];
  GlobalSearchResults? _results;
  bool _loading = false;
  String? _error;
  int _requestId = 0;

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

  Future<void> _search([String? requestedQuery]) async {
    final query = (requestedQuery ?? _queryController.text).trim();
    if (query.isEmpty) return;
    _queryController.text = query;
    final requestId = ++_requestId;
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final results = await _service.search(query);
      if (!mounted || requestId != _requestId) return;
      final preferences = await SharedPreferences.getInstance();
      final recents = [
        query,
        ..._recentSearches.where(
          (item) => item.toLowerCase() != query.toLowerCase(),
        ),
      ].take(8).toList();
      await preferences.setStringList(_recentSearchesKey, recents);
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _results = results;
        _recentSearches = recents;
        _loading = false;
      });
    } catch (error) {
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _error = error.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  @override
  void dispose() {
    _requestId++;
    _queryController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final counts = _results?.counts ?? const <String, int>{};
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          leading: const HealthBridgeBackButton(),
          title: const Text('অনুসন্ধান / Search'),
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: TextField(
                key: const ValueKey('global-search-input'),
                controller: _queryController,
                textInputAction: TextInputAction.search,
                onSubmitted: _search,
                decoration: InputDecoration(
                  hintText: 'ডাক্তার, ওষুধ বা ফার্মেসি খুঁজুন / Search all',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: IconButton(
                    tooltip: 'Search',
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
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text('সাম্প্রতিক অনুসন্ধান / Recent searches'),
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
            const Padding(
              padding: EdgeInsets.all(8),
              child: Text('নমুনা ডেটা · Sample data'),
            ),
            TabBar(
              labelColor: AppColors.primary,
              tabs: [
                Tab(text: 'ডাক্তার (${counts['doctors'] ?? 0})'),
                Tab(text: 'ওষুধ (${counts['medicines'] ?? 0})'),
                Tab(text: 'ফার্মেসি (${counts['pharmacies'] ?? 0})'),
              ],
            ),
            Expanded(
              child: TabBarView(
                children: [
                  _resultsList('doctors'),
                  _resultsList('medicines'),
                  _resultsList('pharmacies'),
                ],
              ),
            ),
          ],
        ),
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
      loading: _loading,
      error: _error,
      isEmpty: !_loading && _error == null && entries.isEmpty,
      onRetry: _search,
      emptyMessage: 'অনুসন্ধানের ফলাফল নেই / No results',
      child: ListView.builder(
        itemCount: entries.length,
        itemBuilder: (context, index) {
          final item = entries[index];
          final title = switch (category) {
            'doctors' => item['name']?.toString() ?? '',
            'medicines' => item['brand_name']?.toString() ?? '',
            _ => item['name']?.toString() ?? '',
          };
          final subtitle = switch (category) {
            'doctors' =>
              '${item['specialty'] ?? ''} · ${item['hospital'] ?? ''}',
            'medicines' =>
              '${item['generic_name'] ?? ''} · ${item['strength'] ?? ''}',
            _ => '${item['area'] ?? ''} · ${item['address'] ?? ''}',
          };
          final distance = item['distance_km'];
          return Card(
            child: ListTile(
              leading: Icon(
                category == 'doctors'
                    ? Icons.medical_services_outlined
                    : category == 'medicines'
                        ? Icons.medication_outlined
                        : Icons.local_pharmacy_outlined,
              ),
              title: Text(title),
              subtitle: Text([
                subtitle,
                if (distance is num) '${distance.toStringAsFixed(1)} km',
              ].where((part) => part.trim().isNotEmpty).join(' · ')),
            ),
          );
        },
      ),
    );
  }
}

import 'package:flutter/material.dart';
import '../../shared/widgets/glass_components.dart';
import '../../core/services/demo_service.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/widgets/list_state.dart';
import '../../shared/localization/app_strings.dart';

class HealthRecordsScreen extends StatefulWidget {
  final DemoService? service;

  const HealthRecordsScreen({super.key, this.service});

  @override
  State<HealthRecordsScreen> createState() => _HealthRecordsScreenState();
}

class _HealthRecordsScreenState extends State<HealthRecordsScreen> {
  late final DemoService _service = widget.service ?? DemoService();
  List<Map<String, dynamic>> _records = [];
  List<Map<String, dynamic>> _familyMembers = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    DemoService.recordRevision.addListener(_onRecordsChanged);
    _load();
  }

  void _onRecordsChanged() {
    if (mounted) _load();
  }

  @override
  void dispose() {
    DemoService.recordRevision.removeListener(_onRecordsChanged);
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    var recordsFailed = false;
    try {
      final records = await _service.getRecords();
      if (!mounted) return;
      _records = records;
    } catch (_) {
      recordsFailed = true;
    }

    try {
      final familyMembers = await _service.getFamilyMembers();
      if (!mounted) return;
      _familyMembers = familyMembers;
    } catch (_) {
      // Keep records visible even if family list fails independently.
    }

    if (!mounted) return;
    setState(() {
      _error = recordsFailed
          ? AppStrings.text(context, 'records.load_failed')
          : null;
      _loading = false;
    });
  }

  Future<void> _addRecord({bool medicineReminderOnly = false}) async {
    var titleValue = '';
    var detailsValue = '';
    String type = medicineReminderOnly ? 'medicine' : 'prescription';
    var morning = false;
    var noon = false;
    var night = false;
    await showDialog<void>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(AppStrings.text(context, 'records.add')),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!medicineReminderOnly)
                  DropdownButtonFormField<String>(
                    initialValue: type,
                    items: const [
                      DropdownMenuItem(
                          value: 'prescription', child: Text('Prescription')),
                      DropdownMenuItem(
                          value: 'medicine', child: Text('Medicine')),
                      DropdownMenuItem(
                          value: 'vaccine', child: Text('Vaccine')),
                    ],
                    onChanged: (value) =>
                        setDialogState(() => type = value ?? 'prescription'),
                  ),
                TextField(
                  onChanged: (value) => titleValue = value,
                  decoration: const InputDecoration(labelText: 'শিরোনাম'),
                ),
                TextField(
                  onChanged: (value) => detailsValue = value,
                  decoration: const InputDecoration(labelText: 'বিবরণ'),
                ),
                if (medicineReminderOnly || type == 'medicine') ...[
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('সকাল / Morning'),
                    value: morning,
                    onChanged: (value) =>
                        setDialogState(() => morning = value ?? false),
                  ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('দুপুর / Noon'),
                    value: noon,
                    onChanged: (value) =>
                        setDialogState(() => noon = value ?? false),
                  ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('রাত / Night'),
                    value: night,
                    onChanged: (value) =>
                        setDialogState(() => night = value ?? false),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('বাতিল'),
            ),
            ElevatedButton(
              onPressed: () async {
                final trimmedTitle = titleValue.trim();
                if (trimmedTitle.isEmpty) {
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    const SnackBar(
                      content: Text('শিরোনাম লিখুন · Please enter a title'),
                    ),
                  );
                  return;
                }
                try {
                  final created = await _service.createRecord({
                    'record_type': type,
                    'title': trimmedTitle,
                    'details': detailsValue.trim(),
                    'morning': morning,
                    'noon': noon,
                    'night': night,
                  });
                  if (!dialogContext.mounted) return;
                  Navigator.pop(dialogContext);
                  if (mounted) {
                    setState(() {
                      _records = [created, ..._records];
                    });
                  }
                  await _load();
                } catch (error) {
                  if (!dialogContext.mounted) return;
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    SnackBar(
                      content: Text(
                        error.toString().replaceFirst('Exception: ', ''),
                      ),
                    ),
                  );
                }
              },
              child: const Text('সংরক্ষণ'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _addFamilyMember() async {
    var nameValue = '';
    var relationshipValue = '';
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('পরিবারের সদস্য যোগ / Add family member'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              onChanged: (value) => nameValue = value,
              decoration: const InputDecoration(labelText: 'নাম / Name'),
            ),
            TextField(
              onChanged: (value) => relationshipValue = value,
              decoration: const InputDecoration(
                labelText: 'সম্পর্ক / Relationship',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('বাতিল / Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (nameValue.trim().isEmpty ||
                  relationshipValue.trim().isEmpty) {
                return;
              }
              try {
                await _service.createFamilyMember(
                  name: nameValue.trim(),
                  relationship: relationshipValue.trim(),
                );
                if (!dialogContext.mounted) return;
                Navigator.pop(dialogContext);
                await _load();
              } catch (error) {
                if (!dialogContext.mounted) return;
                ScaffoldMessenger.of(dialogContext).showSnackBar(
                  SnackBar(
                    content: Text(
                      error.toString().replaceFirst('Exception: ', ''),
                    ),
                  ),
                );
              }
            },
            child: const Text('সংরক্ষণ / Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteFamilyMember(String id) async {
    try {
      await _service.deleteFamilyMember(id);
      await _load();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          leading: const HealthBridgeBackButton(),
          title: Text(AppStrings.text(context, 'records.title')),
          actions: [
            IconButton(
              tooltip: 'Refresh',
              onPressed: _load,
              icon: const Icon(Icons.refresh_rounded),
            ),
            PopupMenuButton<String>(
              tooltip: 'Add',
              onSelected: (value) {
                if (value == 'family') {
                  _addFamilyMember();
                } else {
                  _addRecord(medicineReminderOnly: value == 'reminder');
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(
                    value: 'record', child: Text('Add health record')),
                PopupMenuItem(
                    value: 'family', child: Text('Add family member')),
                PopupMenuItem(
                    value: 'reminder', child: Text('Add medicine reminder')),
              ],
              icon: const Icon(Icons.add),
            ),
          ],
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Records'),
              Tab(text: 'Family'),
              Tab(text: 'Reminders'),
            ],
          ),
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(
                AppStrings.text(context, 'records.sample'),
                style: const TextStyle(color: AppColors.textSecondary),
              ),
            ),
            Expanded(
              child: TabBarView(
                children: [
                  _recordsList(),
                  _familyList(),
                  _recordsList(remindersOnly: true),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _recordsList({bool remindersOnly = false}) {
    final records = remindersOnly
        ? _records
            .where((record) => record['record_type'] == 'medicine')
            .toList()
        : _records;
    return ListStateView(
      loading: _loading,
      error: _error,
      isEmpty: !_loading && _error == null && records.isEmpty,
      onRetry: _load,
      emptyMessage: remindersOnly
          ? 'No medicine reminders saved.'
          : AppStrings.text(context, 'records.none'),
      child: ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: records.length,
        itemBuilder: (_, index) {
          final record = records[index];
          final id = record['id']?.toString() ?? '';
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          record['title']?.toString() ?? '',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () async {
                          final messenger = ScaffoldMessenger.of(context);
                          try {
                            await _service.deleteRecord(id);
                            await _load();
                          } catch (error) {
                            if (!mounted) return;
                            messenger.showSnackBar(
                              SnackBar(
                                content: Text(
                                  error.toString().replaceFirst(
                                        'Exception: ',
                                        '',
                                      ),
                                ),
                              ),
                            );
                          }
                        },
                      ),
                    ],
                  ),
                  Text(record['details']?.toString() ?? ''),
                  if (record['record_type'] == 'medicine')
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final period in ['morning', 'noon', 'night'])
                          FilterChip(
                            label: Text({
                              'morning': 'সকাল · Morning',
                              'noon': 'দুপুর · Noon',
                              'night': 'রাত · Night',
                            }[period]!),
                            selected: record[period] as bool? ?? false,
                            onSelected: (value) async {
                              final messenger = ScaffoldMessenger.of(context);
                              try {
                                await _service
                                    .updateRecord(id, {period: value});
                                await _load();
                              } catch (error) {
                                if (!mounted) return;
                                messenger.showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      error.toString().replaceFirst(
                                            'Exception: ',
                                            '',
                                          ),
                                    ),
                                  ),
                                );
                              }
                            },
                          ),
                      ],
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _familyList() => ListStateView(
        loading: _loading,
        error: _error,
        isEmpty: !_loading && _error == null && _familyMembers.isEmpty,
        onRetry: _load,
        emptyMessage: 'No family members added.',
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            for (final member in _familyMembers)
              Card(
                child: ListTile(
                  title: Text(member['name']?.toString() ?? ''),
                  subtitle: Text(member['relationship']?.toString() ?? ''),
                  trailing: IconButton(
                    tooltip: 'Remove family member',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () =>
                        _deleteFamilyMember(member['id'].toString()),
                  ),
                ),
              ),
          ],
        ),
      );
}

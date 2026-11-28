import 'package:flutter/material.dart';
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
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final records = await _service.getRecords();
      if (!context.mounted) return;
      setState(() => _records = records);
    } catch (_) {
      if (!context.mounted) return;
      setState(
        () => _error = AppStrings.text(context, 'records.load_failed'),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _addRecord() async {
    final title = TextEditingController();
    final details = TextEditingController();
    String type = 'prescription';
    await showDialog<void>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(AppStrings.text(context, 'records.add')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: type,
                items: const [
                  DropdownMenuItem(
                      value: 'prescription', child: Text('Prescription')),
                  DropdownMenuItem(value: 'medicine', child: Text('Medicine')),
                  DropdownMenuItem(value: 'vaccine', child: Text('Vaccine')),
                ],
                onChanged: (value) =>
                    setDialogState(() => type = value ?? 'prescription'),
              ),
              TextField(
                  controller: title,
                  decoration: const InputDecoration(labelText: 'শিরোনাম')),
              TextField(
                  controller: details,
                  decoration: const InputDecoration(labelText: 'বিবরণ')),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('বাতিল')),
            ElevatedButton(
              onPressed: () async {
                try {
                  await _service.createRecord({
                    'record_type': type,
                    'title': title.text,
                    'details': details.text,
                  });
                  if (!dialogContext.mounted) return;
                  Navigator.pop(dialogContext);
                  await _load();
                } catch (_) {
                  if (!dialogContext.mounted) return;
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    const SnackBar(content: Text('রেকর্ড সংরক্ষণ করা যায়নি')),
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.text(context, 'records.title')),
        actions: [
          IconButton(onPressed: _addRecord, icon: const Icon(Icons.add)),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(8),
            child: Text(AppStrings.text(context, 'records.sample'),
                style: const TextStyle(color: AppColors.textSecondary)),
          ),
          Expanded(
            child: ListStateView(
              loading: _loading,
              error: _error,
              isEmpty: !_loading && _error == null && _records.isEmpty,
              onRetry: _load,
              emptyMessage: AppStrings.text(context, 'records.none'),
              child: ListView.builder(
                padding: const EdgeInsets.all(12),
                itemCount: _records.length,
                itemBuilder: (_, index) {
                  final record = _records[index];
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
                                child: Text(record['title']?.toString() ?? '',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold)),
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete_outline),
                                onPressed: () async {
                                  final messenger =
                                      ScaffoldMessenger.of(context);
                                  final errorMessage = AppStrings.text(
                                    context,
                                    'records.delete_failed',
                                  );
                                  try {
                                    await _service.deleteRecord(id);
                                    await _load();
                                  } catch (_) {
                                    if (!mounted) return;
                                    messenger.showSnackBar(
                                      SnackBar(
                                        content: Text(errorMessage),
                                      ),
                                    );
                                  }
                                },
                              ),
                            ],
                          ),
                          Text(record['details']?.toString() ?? ''),
                          if (record['record_type'] == 'medicine')
                            Row(
                              children: [
                                for (final period in [
                                  'morning',
                                  'noon',
                                  'night'
                                ])
                                  Expanded(
                                    child: FilterChip(
                                      label: Text({
                                        'morning': 'সকাল',
                                        'noon': 'দুপুর',
                                        'night': 'রাত',
                                      }[period]!),
                                      selected:
                                          record[period] as bool? ?? false,
                                      onSelected: (value) async {
                                        final messenger =
                                            ScaffoldMessenger.of(context);
                                        final errorMessage = AppStrings.text(
                                          context,
                                          'records.update_failed',
                                        );
                                        try {
                                          await _service.updateRecord(
                                            id,
                                            {period: value},
                                          );
                                          await _load();
                                        } catch (_) {
                                          if (!mounted) return;
                                          messenger.showSnackBar(
                                            SnackBar(
                                              content: Text(errorMessage),
                                            ),
                                          );
                                        }
                                      },
                                    ),
                                  ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

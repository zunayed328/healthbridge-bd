import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../shared/widgets/glass_components.dart';
import '../../core/utils/csv_download_stub.dart'
    if (dart.library.html) '../../core/utils/csv_download_web.dart'
    as csv_download;
import '../../core/services/demo_service.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/widgets/list_state.dart';

class PaymentHistoryScreen extends StatefulWidget {
  final DemoService? service;

  const PaymentHistoryScreen({super.key, this.service});

  @override
  State<PaymentHistoryScreen> createState() => _PaymentHistoryScreenState();
}

class _PaymentHistoryScreenState extends State<PaymentHistoryScreen> {
  late final DemoService _service = widget.service ?? DemoService();
  List<_DemoTransaction> _transactions = [];
  bool _loading = true;
  String? _error;
  String _selectedMonth = 'all';

  @override
  void initState() {
    super.initState();
    DemoService.orderRevision.addListener(_onOrdersChanged);
    _load();
  }

  void _onOrdersChanged() {
    if (mounted) _load();
  }

  @override
  void dispose() {
    DemoService.orderRevision.removeListener(_onOrdersChanged);
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final orders = await _service.getOrders();
      final appointments = await _service.getAppointments();
      final transactions = <_DemoTransaction>[
        for (final order in orders)
          _DemoTransaction(
            title: 'ওষুধ অর্ডার · Medicine order',
            amount: (order['total'] as num?)?.toInt() ?? 0,
            status: order['payment_status']?.toString() ?? 'unknown',
            date: DateTime.tryParse(order['created_at']?.toString() ?? ''),
            source: 'অর্ডার / Order',
          ),
        for (final appointment in appointments)
          _DemoTransaction(
            title: appointment.doctorName,
            amount: appointment.fee,
            status: appointment.paymentStatus == 'paid'
                ? 'paid'
                : appointment.status,
            date: DateTime.tryParse(appointment.date),
            source: 'অ্যাপয়েন্টমেন্ট / Appointment',
          ),
      ]..sort((a, b) {
          if (a.date == null && b.date == null) return 0;
          if (a.date == null) return 1;
          if (b.date == null) return -1;
          return b.date!.compareTo(a.date!);
        });
      if (!mounted) return;
      setState(() {
        _transactions = transactions;
        if (_selectedMonth != 'all' &&
            !transactions.any((item) => item.monthKey == _selectedMonth)) {
          _selectedMonth = 'all';
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'লেনদেনের নমুনা তথ্য লোড করা যায়নি');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<_DemoTransaction> get _filteredTransactions => _selectedMonth == 'all'
      ? _transactions
      : _transactions
          .where((transaction) => transaction.monthKey == _selectedMonth)
          .toList();

  List<String> get _months => [
        'all',
        ..._transactions
            .map((transaction) => transaction.monthKey)
            .whereType<String>()
            .toSet()
            .toList()
          ..sort((a, b) => b.compareTo(a)),
      ];

  @override
  Widget build(BuildContext context) {
    final visible = _filteredTransactions;
    final total = visible.fold<int>(0, (sum, item) => sum + item.amount);
    return Scaffold(
      appBar: AppBar(
        leading: const HealthBridgeBackButton(),
        title: const Text('পেমেন্ট ইতিহাস / Payment history'),
        actions: [
          if (kIsWeb)
            IconButton(
              key: const ValueKey('payment-history-export-csv'),
              tooltip: 'CSV রপ্তানি / Export CSV',
              onPressed: _exportCsv,
              icon: const Icon(Icons.download_outlined),
            ),
          IconButton(
            tooltip: 'আবার চেষ্টা করুন / Retry',
            onPressed: _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Chip(label: Text('DEMO · কোনো বাস্তব লেনদেন নয়')),
            ),
          ),
          Card(
            margin: const EdgeInsets.all(16),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: _summary('নমুনা এন্ট্রি', '${visible.length}'),
                  ),
                  Expanded(
                    child: _summary('ডেমো মোট', '৳$total'),
                  ),
                  Expanded(
                    child: _summary('বাস্তব চার্জ', '৳0'),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: DropdownButtonFormField<String>(
              initialValue: _selectedMonth,
              decoration: const InputDecoration(
                labelText: 'মাস / Month',
                prefixIcon: Icon(Icons.calendar_month_outlined),
              ),
              items: [
                for (final month in _months)
                  DropdownMenuItem(
                    value: month,
                    child: Text(month == 'all' ? 'সব মাস / All months' : month),
                  ),
              ],
              onChanged: (value) =>
                  setState(() => _selectedMonth = value ?? 'all'),
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Text(
              'Retry ও refund কেবল ডেমো লেবেল; কোনো অর্থ ফেরত বা চার্জ হয় না।',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
            ),
          ),
          Expanded(
            child: ListStateView(
              loading: _loading,
              error: _error,
              isEmpty: !_loading && _error == null && visible.isEmpty,
              onRetry: _load,
              emptyMessage: 'কোনো নমুনা লেনদেন নেই',
              child: _groupedTransactions(visible),
            ),
          ),
        ],
      ),
    );
  }

  void _exportCsv() {
    final transactions = _filteredTransactions;
    if (transactions.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('রপ্তানির জন্য কোনো এন্ট্রি নেই')),
      );
      return;
    }
    final rows = <List<String>>[
      ['DEMO - no real payments', '', '', '', ''],
      ['Type', 'Description', 'Amount (BDT)', 'Status', 'Date'],
      for (final transaction in transactions)
        [
          transaction.source,
          transaction.title,
          transaction.amount.toString(),
          'DEMO · ${transaction.status}',
          transaction.dateLabel,
        ],
    ];
    final contents =
        rows.map((row) => row.map(_escapeCsv).join(',')).join('\r\n');
    final month = _selectedMonth == 'all' ? 'all' : _selectedMonth;
    csv_download.downloadCsv(
      'healthbridge-payment-history-$month.csv',
      contents,
    );
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('ডেমো CSV ডাউনলোড হয়েছে / CSV downloaded')),
    );
  }

  String _escapeCsv(String value) => '"${value.replaceAll('"', '""')}"';

  Widget _summary(String label, String value) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: const TextStyle(
                  fontSize: 11, color: AppColors.textSecondary)),
          const SizedBox(height: 4),
          Text(value,
              style: const TextStyle(
                  color: AppColors.primaryDark, fontWeight: FontWeight.bold)),
        ],
      );

  Widget _groupedTransactions(List<_DemoTransaction> transactions) {
    final grouped = <String, List<_DemoTransaction>>{};
    for (final transaction in transactions) {
      final month = transaction.monthKey ?? 'undated';
      grouped.putIfAbsent(month, () => []).add(transaction);
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        children: [
          for (final entry in grouped.entries) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 12, 4, 4),
              child: Text(
                entry.key == 'undated'
                    ? 'তারিখ নেই / Date unavailable'
                    : entry.key,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            for (final transaction in entry.value) _transactionCard(transaction),
          ],
        ],
      ),
    );
  }

  Widget _transactionCard(_DemoTransaction transaction) => Card(
        child: ListTile(
          leading: const CircleAvatar(
            backgroundColor: AppColors.primaryLight,
            child: Icon(Icons.receipt_long, color: AppColors.primary),
          ),
          title: Text(transaction.title),
          subtitle: Text(
            '${transaction.source}\n${transaction.dateLabel}\n'
            'DEMO · ${transaction.status}',
          ),
          isThreeLine: true,
          trailing: Text(
            '৳${transaction.amount}',
            style: const TextStyle(
                color: AppColors.primary, fontWeight: FontWeight.bold),
          ),
        ),
      );
}

class _DemoTransaction {
  final String title;
  final int amount;
  final String status;
  final DateTime? date;
  final String source;

  const _DemoTransaction({
    required this.title,
    required this.amount,
    required this.status,
    required this.date,
    required this.source,
  });

  String? get monthKey => date == null
      ? null
      : '${date!.year}-${date!.month.toString().padLeft(2, '0')}';

  String get dateLabel => date == null
      ? 'তারিখ নেই / Date unavailable'
      : '${date!.year}-${date!.month.toString().padLeft(2, '0')}-'
          '${date!.day.toString().padLeft(2, '0')}';
}

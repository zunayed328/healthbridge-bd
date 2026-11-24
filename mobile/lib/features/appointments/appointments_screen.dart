import 'package:flutter/material.dart';
import '../../core/services/demo_service.dart';
import '../../shared/theme/app_colors.dart';
import '../doctor/doctor_feedback_screen.dart';

class AppointmentsScreen extends StatefulWidget {
  final DemoService? service;

  const AppointmentsScreen({super.key, this.service});

  @override
  State<AppointmentsScreen> createState() => _AppointmentsScreenState();
}

class _AppointmentsScreenState extends State<AppointmentsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  late final DemoService _service = widget.service ?? DemoService();
  List<DemoAppointment> _appointments = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this);
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final appointments = await _service.getAppointments();
      if (!mounted) return;
      setState(() => _appointments = appointments);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'অ্যাপয়েন্টমেন্ট লোড করা যায়নি');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('আমার অ্যাপয়েন্টমেন্ট'),
        bottom: TabBar(
          controller: _tabs,
          tabs: const [
            Tab(text: 'আসন্ন'),
            Tab(text: 'সম্পন্ন'),
            Tab(text: 'বাতিল'),
          ],
        ),
      ),
      body: Column(
        children: [
          const Padding(
            padding: EdgeInsets.all(8),
            child: Text(
              'নমুনা ডেটা · Sample data',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(_error!),
                            TextButton(
                                onPressed: _load,
                                child: const Text('আবার চেষ্টা করুন')),
                          ],
                        ),
                      )
                    : TabBarView(
                        controller: _tabs,
                        children: [
                          _buildList('upcoming'),
                          _buildList('completed'),
                          _buildList('cancelled'),
                        ],
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildList(String status) {
    final appointments =
        _appointments.where((item) => item.status == status).toList();
    if (appointments.isEmpty) {
      return const Center(child: Text('কোন অ্যাপয়েন্টমেন্ট নেই'));
    }
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: appointments.length,
      itemBuilder: (_, index) {
        final item = appointments[index];
        return Card(
          child: ListTile(
            title: Text(item.doctorName),
            subtitle: Text(
                '${item.specialty}\n${item.date} · ${item.time}\n${item.consultationType} · ৳${item.fee}'),
            isThreeLine: true,
            trailing: status == 'upcoming'
                ? TextButton(
                    onPressed: () async {
                      await _service.cancelAppointment(item.id);
                      await _load();
                    },
                    child: const Text('বাতিল'),
                  )
                : status == 'completed'
                    ? TextButton(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                DoctorFeedbackScreen(appointmentId: item.id),
                          ),
                        ),
                        child: const Text('মতামত'),
                      )
                    : null,
          ),
        );
      },
    );
  }
}

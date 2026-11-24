import 'package:flutter/material.dart';
import '../../core/services/demo_service.dart';
import '../../shared/theme/app_colors.dart';
import 'doctor_booking_screen.dart';

class DoctorScreen extends StatefulWidget {
  final DemoService? service;

  const DoctorScreen({super.key, this.service});

  @override
  State<DoctorScreen> createState() => _DoctorScreenState();
}

class _DoctorScreenState extends State<DoctorScreen> {
  late final DemoService _service = widget.service ?? DemoService();
  final TextEditingController _searchController = TextEditingController();
  List<DemoDoctor> _doctors = [];
  bool _loading = true;
  String? _error;
  String _specialty = 'সব';
  String _sort = 'দূরত্ব';

  static const _specialties = ['সব', 'সাধারণ', 'সাধারণ স্ত্রীরোগ', 'শিশু'];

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
      final doctors = await _service.getDoctors();
      if (!mounted) return;
      setState(() => _doctors = doctors);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'ডাক্তারের তথ্য লোড করা যায়নি');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<DemoDoctor> get _filtered {
    final query = _searchController.text.toLowerCase();
    var result = _doctors.where((doctor) {
      final specialtyMatch =
          _specialty == 'সব' || doctor.specialty == _specialty;
      final queryMatch = query.isEmpty ||
          doctor.name.toLowerCase().contains(query) ||
          doctor.specialty.toLowerCase().contains(query);
      return specialtyMatch && queryMatch;
    }).toList();
    if (_sort == 'ফি') {
      result.sort((a, b) => a.fee.compareTo(b.fee));
    } else {
      result.sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('ডাক্তার খুঁজুন'),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Sort',
            initialValue: _sort,
            onSelected: (value) => setState(() => _sort = value),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'দূরত্ব', child: Text('দূরত্ব')),
              PopupMenuItem(value: 'ফি', child: Text('ফি')),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            color: AppColors.warningLight,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: const Text(
              'নমুনা ডেটা · Sample data',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              controller: _searchController,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                hintText: 'ডাক্তার বা বিশেষজ্ঞতা খুঁজুন',
                prefixIcon: Icon(Icons.search),
              ),
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: _specialties.map((item) {
                final selected = item == _specialty;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(item),
                    selected: selected,
                    onSelected: (_) => setState(() => _specialty = item),
                  ),
                );
              }).toList(),
            ),
          ),
          Expanded(child: _buildList()),
        ],
      ),
    );
  }

  Widget _buildList() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!),
            TextButton(onPressed: _load, child: const Text('আবার চেষ্টা করুন')),
          ],
        ),
      );
    }
    final doctors = _filtered;
    if (doctors.isEmpty) {
      return const Center(child: Text('কোন ডাক্তার পাওয়া যায়নি'));
    }
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: doctors.length,
      itemBuilder: (_, index) => _buildCard(doctors[index]),
    );
  }

  Widget _buildCard(DemoDoctor doctor) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            const CircleAvatar(
              radius: 28,
              backgroundColor: AppColors.primaryLight,
              child: Icon(Icons.person, color: AppColors.primary, size: 30),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(doctor.name,
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  Text(doctor.specialty,
                      style: const TextStyle(color: AppColors.primary)),
                  Text(doctor.hospital,
                      style: const TextStyle(
                          fontSize: 12, color: AppColors.textSecondary)),
                  Text(
                      '${doctor.experienceYears} বছর · ${doctor.distanceKm} km · ৳${doctor.fee}',
                      style: const TextStyle(fontSize: 12)),
                ],
              ),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                    builder: (_) => DoctorBookingScreen(doctor: doctor)),
              ),
              child: const Text('বুক'),
            ),
          ],
        ),
      ),
    );
  }
}

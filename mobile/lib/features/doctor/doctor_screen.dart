import 'package:flutter/material.dart';

class DoctorScreen extends StatefulWidget {
  const DoctorScreen({super.key});

  @override
  State<DoctorScreen> createState() => _DoctorScreenState();
}

class _DoctorScreenState extends State<DoctorScreen> {
  String _selectedSpecialty = 'All';
  String _searchQuery = '';

  final List<String> _specialties = [
    'All',
    'General',
    'Cardiologist',
    'Pediatrician',
    'Gynecologist',
    'Neurologist',
    'Dermatologist',
    'Orthopedic',
  ];

  final List<Map<String, dynamic>> _sampleDoctors = [
    {'name': 'Dr. Aminul Islam', 'specialty': 'Cardiologist', 'hospital': 'Dhaka Medical College', 'experience': '15 years', 'rating': 4.8, 'fee': 800, 'available': true, 'icon': '🫀'},
    {'name': 'Dr. Fatema Begum', 'specialty': 'Gynecologist', 'hospital': 'Square Hospital', 'experience': '12 years', 'rating': 4.9, 'fee': 1000, 'available': true, 'icon': '👩‍⚕️'},
    {'name': 'Dr. Rafiqul Hasan', 'specialty': 'Pediatrician', 'hospital': 'Shishu Hospital', 'experience': '10 years', 'rating': 4.7, 'fee': 600, 'available': false, 'icon': '👶'},
    {'name': 'Dr. Nasreen Akter', 'specialty': 'Neurologist', 'hospital': 'BSMMU', 'experience': '18 years', 'rating': 4.9, 'fee': 1200, 'available': true, 'icon': '🧠'},
    {'name': 'Dr. Karim Uddin', 'specialty': 'General', 'hospital': 'Mugda Medical', 'experience': '8 years', 'rating': 4.5, 'fee': 400, 'available': true, 'icon': '🩺'},
    {'name': 'Dr. Shahana Parvin', 'specialty': 'Dermatologist', 'hospital': 'Popular Hospital', 'experience': '9 years', 'rating': 4.6, 'fee': 700, 'available': true, 'icon': '🔬'},
  ];

  List<Map<String, dynamic>> get _filteredDoctors {
    return _sampleDoctors.where((doctor) {
      final matchesSpecialty = _selectedSpecialty == 'All' ||
          doctor['specialty'] == _selectedSpecialty;
      final query = _searchQuery.toLowerCase();
      final matchesSearch = query.isEmpty ||
          doctor['name'].toString().toLowerCase().contains(query) ||
          doctor['specialty'].toString().toLowerCase().contains(query);
      return matchesSpecialty && matchesSearch;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text('Find a Doctor', style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF212121),
        elevation: 0,
      ),
      body: Column(
        children: [
          _buildSampleDataBanner(),
          _buildSearchBar(),
          _buildSpecialtyFilter(),
          Expanded(child: _buildDoctorList()),
        ],
      ),
    );
  }

  Widget _buildSampleDataBanner() => Container(
        width: double.infinity,
        color: const Color(0xFFFFF8E1),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: const Text(
          '⚠️ Sample data — Demo doctors for prototype only',
          style: TextStyle(fontSize: 11, color: Color(0xFFE65100)),
          textAlign: TextAlign.center,
        ),
      );

  Widget _buildSearchBar() => Container(
        color: Colors.white,
        padding: const EdgeInsets.all(12),
        child: TextField(
          onChanged: (value) => setState(() => _searchQuery = value),
          decoration: InputDecoration(
            hintText: 'Search doctors by name or specialty...',
            hintStyle: const TextStyle(fontSize: 13),
            prefixIcon: const Icon(Icons.search),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
            filled: true,
            fillColor: const Color(0xFFF5F7FA),
            isDense: true,
          ),
        ),
      );

  Widget _buildSpecialtyFilter() => Container(
        color: Colors.white,
        height: 44,
        child: ListView.builder(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          itemCount: _specialties.length,
          itemBuilder: (context, index) {
            final specialty = _specialties[index];
            final selected = specialty == _selectedSpecialty;
            return GestureDetector(
              onTap: () => setState(() => _selectedSpecialty = specialty),
              child: Container(
                margin: const EdgeInsets.only(right: 8),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                decoration: BoxDecoration(
                  color: selected ? const Color(0xFF2196F3) : const Color(0xFFF5F7FA),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: selected ? const Color(0xFF2196F3) : const Color(0xFFE0E0E0),
                  ),
                ),
                child: Text(
                  specialty,
                  style: TextStyle(
                    fontSize: 12,
                    color: selected ? Colors.white : const Color(0xFF424242),
                    fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
              ),
            );
          },
        ),
      );

  Widget _buildDoctorList() {
    final doctors = _filteredDoctors;
    if (doctors.isEmpty) {
      return const Center(child: Text('No doctors found for this search'));
    }
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: doctors.length,
      itemBuilder: (context, index) => _buildDoctorCard(doctors[index]),
    );
  }

  Widget _buildDoctorCard(Map<String, dynamic> doctor) {
    final available = doctor['available'] as bool;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            CircleAvatar(
              radius: 28,
              backgroundColor: const Color(0xFFE3F2FD),
              child: Text(doctor['icon'], style: const TextStyle(fontSize: 26)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(doctor['name'], style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  Text(doctor['specialty'], style: const TextStyle(color: Color(0xFF2196F3), fontSize: 12)),
                  const SizedBox(height: 2),
                  Text(doctor['hospital'], style: const TextStyle(fontSize: 12, color: Color(0xFF757575))),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(Icons.star, size: 14, color: Color(0xFFFFB300)),
                      const SizedBox(width: 2),
                      Text('${doctor['rating']}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                      const SizedBox(width: 10),
                      const Icon(Icons.work_outline, size: 13, color: Color(0xFF9E9E9E)),
                      const SizedBox(width: 2),
                      Text(doctor['experience'], style: const TextStyle(fontSize: 12, color: Color(0xFF757575))),
                      const Spacer(),
                      Text('৳${doctor['fee']}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF2196F3))),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              available ? Icons.check_circle : Icons.schedule,
              size: 18,
              color: available ? const Color(0xFF4CAF50) : const Color(0xFFFF9800),
            ),
          ],
        ),
      ),
    );
  }
}
